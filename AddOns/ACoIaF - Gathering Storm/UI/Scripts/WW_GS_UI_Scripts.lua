-- =====================================================================
--  WW_GS_UI_Scripts -- UI-context companion
--
--  Ty Cru121 for the assitance with this script
--
--  The plot-purchase command (CityManager.RequestCommand PURCHASE) exists
--  ONLY in the UI context, not the gameplay-script sandbox. This invisible
--  UI context listens for the CMD_PURCHASE marker improvement and issues the
--  game's real "buy tile" command -- the acquire-plot routine that (unlike
--  raw SetOwner) actually re-applies the Snow yield modifier.
--
--  The plot must be NEUTRAL and purchasable for the command to do anything,
--  so for an in-city tile the sequence is: winterize -> disown -> cmd-purchase.
-- =====================================================================

print("WW_GS_UI_Scripts: loading");

local m_eCmdPurchase = GameInfo.Improvements['IMPROVEMENT_CMD_PURCHASE'].Index;

local function FindClaimCity(pPlot, iPlayer)
	local pCity = Cities.GetPlotPurchaseCity(pPlot);
	if (pCity ~= nil and pCity:GetOwner() == iPlayer) then
		return pCity;
	end
	local pPlayer = Players[iPlayer];
	if (pPlayer == nil) then return nil; end
	local best, bestDist = nil, 999999;
	for _, c in pPlayer:GetCities():Members() do
		local d = Map.GetPlotDistance(pPlot:GetX(), pPlot:GetY(), c:GetX(), c:GetY());
		if (d < bestDist) then bestDist = d; best = c; end
	end
	return best;
end

local function OnImprovementAddedToMap(iX, iY, eImprovement, playerID)
	if (eImprovement ~= m_eCmdPurchase) then return; end

	local pPlot = Map.GetPlot(iX, iY);
	if (pPlot == nil) then return; end

	if (CityManager == nil or CityManager.RequestCommand == nil or CityCommandTypes == nil) then
		print("WW_GS_UI_Scripts[cmd-purchase]: RequestCommand/CityCommandTypes still unavailable (even in UI context)");
		return;
	end

	local pCity = FindClaimCity(pPlot, playerID);
	if (pCity == nil) then
		print(string.format("WW_GS_UI_Scripts[cmd-purchase]: (%d,%d) no target city", iX, iY));
		return;
	end

	local iPlotIndex = pPlot:GetIndex();

	-- DIAGNOSTIC: ask the game which plots this city can actually purchase, and
	-- whether our plot is among them. If it is NOT listed, the command will do
	-- nothing regardless of parameters (the plot isn't a legal purchase target).
	local bIsTarget = false;
	local nTargets  = 0;
	if (CityManager.GetCommandTargets ~= nil and CityCommandResults ~= nil) then
		local tQuery = {};
		tQuery[CityCommandTypes.PARAM_PLOT_PURCHASE] = true;  -- enumerate purchasable plots
		local tTargets = CityManager.GetCommandTargets(pCity, CityCommandTypes.PURCHASE, tQuery);
		local tPlots = tTargets and tTargets[CityCommandResults.PLOTS] or nil;
		if (tPlots ~= nil) then
			nTargets = #tPlots;
			for _, idx in ipairs(tPlots) do
				if (idx == iPlotIndex) then bIsTarget = true; break; end
			end
		end
	end

	-- thisPlotPurchasable=false means the game will NOT sell this tile. The usual
	-- cause is the purchase-range cap: only inner-ring (1-3) tiles can be bought;
	-- a tile from the 4th ring outward is culture-only and can never be purchased,
	-- so the RequestCommand below is a harmless no-op for it.
	print(string.format("WW_GS_UI_Scripts[cmd-purchase]: (%d,%d) city=%d plotIdx=%d owner-before=%d purchasableTargets=%d thisPlotPurchasable=%s",
		iX, iY, pCity:GetID(), iPlotIndex, pPlot:GetOwner(), nTargets, tostring(bIsTarget)));

	-- Try the purchase. PARAM_PLOT_PURCHASE carries the plot index; PARAM_X/PARAM_Y
	-- are set too in case this build keys the command off coordinates.
	local tParameters = {};
	tParameters[CityCommandTypes.PARAM_PLOT_PURCHASE] = iPlotIndex;
	tParameters[CityCommandTypes.PARAM_X] = iX;
	tParameters[CityCommandTypes.PARAM_Y] = iY;
	CityManager.RequestCommand(pCity, CityCommandTypes.PURCHASE, tParameters);
	print("WW_GS_UI_Scripts[cmd-purchase]: RequestCommand PURCHASE issued");
end

Events.ImprovementAddedToMap.Add(OnImprovementAddedToMap);

print("WW_GS_UI_Scripts: loaded, handler registered");
