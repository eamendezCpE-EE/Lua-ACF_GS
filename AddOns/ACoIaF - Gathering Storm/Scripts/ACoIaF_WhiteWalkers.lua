include("InstanceManager.lua");
include("SupportFunctions.lua");
include("NaturalWonderGenerator.lua");
include("MapEnums.lua");

eWhiteWalkerPID=-100;
eWhiteWalkerPlayer=nil;
silent=false;
oathTech=0;
pwwTechs=nil;

function Initialize()
	local aPlayersMajor = PlayerManager.GetAlive();
	for loop, pPlayer in ipairs(aPlayersMajor) do
		local iPlayer = pPlayer:GetID();
		local iPlayerStartPlot = pPlayer:GetStartingPlot();
		if(pPlayer ~= nil) then
			local config = PlayerConfigurations[iPlayer];
			if(GameInfo.Leaders["LEADER_NIGHTKING"].Hash == config:GetLeaderTypeID()) then 
				eWhiteWalkerPID=iPlayer;
				eWhiteWalkerPlayer=Players[eWhiteWalkerPID];
				pwwTechs=Players[eWhiteWalkerPID]:GetTechs();
				if(not silent) then
					print("White Walkers Found! WhiteWalkerID: ", eWhiteWalkerPID, "!");
					
				end
			end
		end
	end
	oathTech=GameInfo.Technologies["TECH_OATHS"].Index;
	-- oathTech=GameInfo.Technologies["LOC_TECH_OATHS_NAME"].Index;
	print("Index: ", oathTech);
end

function InitializeNewGame()
	local aPlayersMajor = PlayerManager.GetAlive();
	for loop, pPlayer in ipairs(aPlayersMajor) do
		local iPlayer = pPlayer:GetID();
		local iPlayerStartPlot = pPlayer:GetStartingPlot();
		if(pPlayer ~= nil) then
			local config = PlayerConfigurations[iPlayer];
			if(GameInfo.Leaders["LEADER_NIGHTKING"].Hash == config:GetLeaderTypeID()) then 
				eWhiteWalkerPID=iPlayer;
				eWhiteWalkerPlayer=Players[eWhiteWalkerPID];
				if(not silent) then
					print("White Walkers Found! WhiteWalkerID: ", eWhiteWalkerPID, "!");
					print("Is it cold in here?");
				end
				TerrainBuilder.SetTerrainType(iPlayerStartPlot, g_TERRAIN_TYPE_SNOW);
				
				local eWhiteWalkerUnits :table = Players[iPlayer]:GetUnits();
				if(not silent) then
					print("Founding Dawn's End"); 
				end
				eWhiteWalkerPlayer:GetCities():Create(iPlayerStartPlot:GetX(), iPlayerStartPlot:GetY());
				if(not silent) then
					print("Kill Nightkings Settler"); 
				end
				units=1;
				for i, pUnit in eWhiteWalkerUnits:Members() do
					if(units==1) then
						UnitManager.Kill(pUnit);
					end
					units=units+1;
				end
			end
		end
	end
end
LuaEvents.NewGameInitialized.Add(InitializeNewGame);

local function OnPlayerTurnActivated( player )
	local currentTurn = Game.GetCurrentGameTurn();
	if(currentTurn==1) then
		if (player == eWhiteWalkerPID) then
			setWhiteWalkerDiplomaticState();
		end
	end
end

function setWhiteWalkerDiplomaticState()
	if(not silent) then
		print("Setting White Walker Diplomatic state");
	end
end

-- Winterization 

-- local m_eSnow = GameInfo.Terrains['TERRAIN_SNOW'].Index;

local function GetWorldBuilderCityMgr()
	if (WorldBuilder ~= nil and WorldBuilder.CityManager ~= nil) then
		return WorldBuilder.CityManager();
	end
	return nil;
end

local function RemoveTrigger(pPlot)
	ImprovementBuilder.SetImprovementType(pPlot, -1, 0); --remove any improvement
end

-- Release the plot from its city. Prefer WorldBuilder.CityManager; fall back
-- to Plot:SetOwner. Returns nothing -- afterwards the plot is unowned.
local function DisownPlot(pPlot, iX, iY)
	local wb = GetWorldBuilderCityMgr();
	if (wb ~= nil) then
		wb:SetPlotOwner(iX, iY, false);
	else
		pPlot:SetOwner(-1, -1, false, true);
	end
end

local function ConvertToSnow(pPlot)
	ResourceBuilder.SetResourceType(pPlot, -1, 0); --remove any resource
	TerrainBuilder.SetTerrainType(pPlot, g_TERRAIN_TYPE_TUNDRA);
	-- if (ResourceBuilder ~= nil) then ResourceBuilder.SetResourceType(pPlot, -1, 0); end
	-- TerrainBuilder.SetTerrainType(pPlot, m_eSnow);
end

-- function WhiteWalker_BringWinter(PlotX, PlotY, ImprovementID, PlayerID, ResourceID, Unknown1, Unknown2)
-- 	local winterize	= GameInfo.Improvements['IMPROVEMENT_WINTERIZE'].Index;
-- 	if (ImprovementID == winterize) then									
-- 		plot = Map.GetPlot(PlotX, PlotY)
-- 		ImprovementBuilder.SetImprovementType(plot, -1, 0); --remove any improvement
-- 		ResourceBuilder.SetResourceType(plot, -1, 0); --remove any resource
-- 		TerrainBuilder.SetTerrainType(plot, g_TERRAIN_TYPE_SNOW);
-- 		if(not silent) then
-- 			print("Is it cold in here?");
-- 		end
-- 	end
-- end

function WhiteWalker_BringWinter(PlotX, PlotY, ImprovementID, PlayerID, ResourceID, Unknown1, Unknown2)
	local winterize	= GameInfo.Improvements['IMPROVEMENT_WINTERIZE'].Index;
	local auto_purchase = GameInfo.Improvements['IMPROVEMENT_CMD_PURCHASE'].Index;
	if (ImprovementID == winterize) then		
		plot = Map.GetPlot(PlotX, PlotY)		
		local iOwner = plot:GetOwner();		
		RemoveTrigger(plot);
		if (iOwner == PlayerID) then
			-- KNOWN LIMITATION -- purchase range (the "4th ring"):
			--   A city can only gold-PURCHASE tiles in its inner rings (1-3);
			--   tiles from the 4th ring outward were acquired by CULTURE and can
			--   only ever be re-acquired by culture, never bought. So for an owned
			--   tile beyond ring 3 this path will disown+convert fine, but the
			--   purchase step is a no-op (the game won't sell it) -> the tile ends
			--   up neutral+snow and the city must culture-grab it back over a few
			--   turns (which then re-applies +3). The UI log shows this as
			--   thisPlotPurchasable=false. Not fixable via purchase; a culture
			--   reclaim or a plot-local yield would be needed for those tiles.
			DisownPlot(plot, PlotX, PlotY);
			ConvertToSnow(plot);
			-- Re-emit the cmd-purchase marker; owned by playerID so UI knows who buys.
			ImprovementBuilder.SetImprovementType(plot, auto_purchase, PlayerID);
			print(string.format("Winterize[winterize-full]: (%d,%d) OWNED by us -> disowned+snow, emitted cmd-purchase marker (player=%d)", PlotX, PlotY, PlayerID));
		else
			-- Unowned (or enemy): just convert. No re-acquire -- when the city
			-- later takes a snow tile it enters ownership as snow and gets +3.
			ConvertToSnow(plot);
			print(string.format("Winterize[winterize-full]: (%d,%d) owner=%d (not us) -> snow only, no claim", PlotX, PlotY, iOwner));
		end			
		if(not silent) then
			print("Is it cold in here?");
		end

	end
end

Events.ImprovementAddedToMap.Add(WhiteWalker_BringWinter);

-- Events.CityProjectCompleted.Add(City_Mine_The_Wall); -- Function call not working

-- function City_Mine_The_Wall(PlayerID, CityID, ProjectID, BuildingIndex, iX, iY, Unknown)
-- 	-- Validate player
-- 	if(not silent) then
-- 		print("City Project Completed");
-- 		print("City Name : ", CityID:GetName());
-- 	end
--     if (PlayerID==eWhiteWalkerPID) then
-- 		-- Get city object
-- 		--local Xity = player:GetCities():FindID(CityID);
-- 		-- Get project type name
-- 		local projectType = GameInfo.Projects[ProjectID].ProjectType;

-- 		if (projectType == "PROJECT_MINE_THE_WALL") then
-- 			if(not silent) then
-- 				print("Mine The Wall Project completed in ", CityID:GetName());
-- 			end
-- 			local cityPlots = CityID:GetPlots();
-- 			local FEATURE_ICE = GameInfo.Features["FEATURE_ICE"].Index

-- 			for loop, plot in ipairs(cityPlots) do
-- 				if plot ~= nil then
-- 					local terrainTypeIndex = plot:GetFeatureType();
-- 					-- local terrainName = TerrainBuilder.GetTerrainType(terrainTypeIndex);
-- 					local plotX = plot:GetX();
-- 					local plotY = plot:GetY();
-- 					if (not silent) then
-- 						--print(string.format("Plot (%d, %d): %s", plotX, plotY, terrainName));
-- 						print(string.format("Plot (%d, %d): %s", plotX, plotY, terrainTypeIndex));
-- 					end
-- 					-- if (terrainName == "LOC_FEATURE_ICE_NAME") then
-- 					-- 	TerrainBuilder.SetTerrainType(plot, g_TERRAIN_TYPE_SNOW);
-- 					-- end
-- 					if (terrainTypeIndex == FEATURE_ICE) then
-- 						TerrainBuilder.SetFeatureType(FeatureTypes.NO_FEATURE);
-- 					end
-- 				end
-- 			end
-- 		end
-- 	end
-- 	if(not silent) then
-- 		print("Function Completed");
-- 	end
-- end

function IsTargetCavalry(unitType)
	local isCavalry = {false, false};
	if(unitType=="LOC_UNIT_BARBARIAN_HORSE_ARCHER_NAME" or unitType=="LOC_UNIT_BARBARIAN_HORSEMAN_NAME" or unitType=="LOC_UNIT_HORSEMAN_NAME" or unitType=="LOC_UNIT_KNIGHT_NAME" or unitType=="LOC_UNIT_KNIGHT_II_NAME" or unitType=="LOC_CIVILIZATION_UNIT_VALE_KNIGHT_NAME" or unitType=="LOC_CIVILIZATION_UNIT_VALE_KNIGHT_II_NAME" or unitType=="LOC_CIVILIZATION_UNIT_REACH_KNIGHT_NAME" or unitType=="LOC_CIVILIZATION_UNIT_REACH_KNIGHT_II_NAME" or unitType=="LOC_CIVILIZATION_UNIT_SCREAMER_NAME" or unitType=="LOC_CIVILIZATION_UNIT_SCREAMER_II_NAME" or unitType=="LOC_CIVILIZATION_UNIT_BLOOD_RIDER_NAME" or unitType=="LOC_CIVILIZATION_UNIT_BLOOD_RIDER_II_NAME") then
		isCavalry[0] = true;
		if(not silent) then
			print("It was cavalry");
		end
		if(unitType=="LOC_UNIT_KNIGHT_II_NAME" or unitType=="LOC_UNIT_VALE_KNIGHT_II_NAME" or unitType=="LOC_UNIT_REACH_KNIGHT_II_NAME" or unitType=="LOC_UNIT_SCREAMER_II_NAME" or unitType=="LOC_UNIT_BLOOD_RIDER_II_NAME") then
			isCavalry[1] = true;
		end
	end
	return isCavalry;
end

function IsTargetDragon(unitType)
	local isDragon = {false, false};
	if(unitType=="LOC_CIVILIZATION_UNIT_DRAGON_NAME" or unitType=="LOC_CIVILIZATION_UNIT_DRAGON_II_NAME") then
		isDragon[0] = true;if(not silent) then
		print("It was a dragon");
	end
		if(unitType=="LOC_CIVILIZATION_UNIT_DRAGON_II_NAME") then
			isDragon[1] = true;
		end
	end
	return isDragon;
end


function WhiteWalkerConvert(loserPID, loserUID, winnerPID, winnerUID)

	if(not silent) then
		print("UnitKilledInCombat:");

		print("Loser PID: ", loserPID, " | Loser UID: ", loserUID);
		print("Winner PID: ", winnerPID, " | Winner UID: ", winnerUID);
	end
	if(winnerPID==eWhiteWalkerPID) then
			if(not silent) then
				print("The Other Unit Won.");
			end
		local wwPlayer = Players[eWhiteWalkerPID];
		local wwUnits :table = wwPlayer:GetUnits();
		local wwPendingUnit = "UNIT_WIGHT";
		local wwUnitID=-1;
		local wwUnitX=-1;
		local wwUnitY=-1;
		local wwUnitType=nil;
		local wwUnitTypeName = "";
		if(pwwTechs:HasTech(oathTech)) then
			print("TECH_OATHS unlocked");
			wwPendingUnit = "UNIT_WIGHT_II";
		end
		for i, wwUnit in wwUnits:Members() do
			wwUnitID=wwUnit:GetID();
			wwUnitType=UnitManager.GetTypeName(wwUnit);
			if(not silent) then
				print("wwUnitID: ", wwUnitID);
				print("wwUnitType: ", wwUnitType);
			end
			if(wwUnitID==winnerUID and (wwUnitType=="LOC_CIVILIZATION_UNIT_WHITE_WALKER_NAME" or wwUnitType=="LOC_CIVILIZATION_UNIT_WHITE_WALKER_II_NAME" or wwUnitType=="LOC_CIVILIZATION_UNIT_WHITE_WALKER_THROWER_NAME" or wwUnitType=="LOC_CIVILIZATION_UNIT_WHITE_WALKER_THROWER_II_NAME" or wwUnitType=="LOC_CIVILIZATION_UNIT_MOUNTED_WW_NAME" or wwUnitType=="LOC_CIVILIZATION_UNIT_MOUNTED_WW_II_NAME" or wwUnitType=="LOC_CIVILIZATION_UNIT_DRAGON_WW_NAME" or wwUnitType=="LOC_CIVILIZATION_UNIT_DRAGON_WW_II_NAME")) then
				if(not silent) then
					print("It was a white walker.");
				end
				wwUnitX=wwUnit:GetX();
				wwUnitY=wwUnit:GetY();
				-- if(wwUnitType~="LOC_CIVILIZATION_UNIT_MOUNTED_WW_NAME" and wwUnitType ~= "LOC_CIVILIZATION_UNIT_MOUNTED_WW_II_NAME") then
				-- 	if(not silent) then
				-- 		print("Winner doesn't have a mount.");
				-- 	end
				local loserPlayer = Players[loserPID];
				local loserUnits :table = loserPlayer:GetUnits();
				local loserUnitID=-1;
				local loserUnitX=-1;
				local loserUnitY=-1;
				local loserUnitType=nil;
				local loserUnitTypeName = "";
				for i, loserUnit in loserUnits:Members() do
				
					loserUnitID=loserUnit:GetID();
					loserUnitType=UnitManager.GetTypeName(loserUnit);
					
					if(loserUnitID==loserUID) then 
						
						if(not silent) then
							print("loserUnitID: ", loserUnitID);
							print("loserUnitType: ", loserUnitType);
						end
						local isDragon = IsTargetDragon(loserUnitType);
						local isCavalry = IsTargetCavalry(loserUnitType);
						if(isDragon[0]) then
							if(not silent) then
								print("Loser was a dragon unit.");
								print("Spawning an undead dragon unit.");
								wwPendingUnit = "UNIT_DRAGON_WW";
							end
							if(isDragon[1]) then
								if(not silent) then
									print("Level II");
								end
								wwPendingUnit = "UNIT_DRAGON_WW_II";
							end
						elseif(isCavalry[0] and (wwUnitType=="LOC_CIVILIZATION_UNIT_WHITE_WALKER_NAME" or wwUnitType=="LOC_CIVILIZATION_UNIT_WHITE_WALKER_II_NAME")) then
							if(not silent) then
								print("Loser was a cavalry unit.");
								print("Deleting White Walker unit.");
								print("Spawning a mounted white walker unit.");
								wwPendingUnit = "UNIT_MOUNTED_WW";
							end
							UnitManager.Kill(wwUnit);
							if(isCavalry[1] or wwUnitType=="LOC_CIVILIZATION_UNIT_WHITE_WALKER_II_NAME") then
								if(not silent) then
									print("Level II");
								end
								wwPendingUnit = "UNIT_MOUNTED_WW_II";
							end
						end
					end
				end
				-- end
				if((wwPendingUnit=="UNIT_WIGHT" or wwPendingUnit=="UNIT_WIGHT_II") and not silent) then
					print("Not a special case, just summoning a wight.");
				end
				UnitManager.InitUnit(eWhiteWalkerPID, wwPendingUnit, wwUnitX,wwUnitY);
			end
		end
	end
end

GameEvents.PlayerTurnStarted.Add(OnPlayerTurnActivated);
Events.UnitKilledInCombat.Add(WhiteWalkerConvert);

Initialize();
print("White Walkers Script Loaded.");