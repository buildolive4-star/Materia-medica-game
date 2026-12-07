package com.example

data class VillageLocation(
    val id: String,
    val name: String,
    val purpose: String,
    val coordinates: String
)

data class VillageCharacter(
    val id: String,
    val name: String,
    val role: String,
    val summary: String
)

data class MissionTask(
    val id: String,
    val title: String,
    val xpReward: Int,
    val isCompleted: Boolean = false
)

data class AssetCategorySummary(
    val category: String,
    val quantity: Int,
    val cloudinaryFolder: String,
    val status: String
)

object Zone01Repository {
    val initialTasks = listOf(
        MissionTask("explore", "Explore the Ancient Village Square", 40),
        MissionTask("find_rishi", "Find Rishi Vedant at the Ashram", 50),
        MissionTask("talk_rishi", "Speak with Rishi Vedant to accept Mission 01", 60),
        MissionTask("collect_scroll", "Collect the First Knowledge Scroll", 100),
        MissionTask("discover_temple", "Discover the Ancient Temple", 100)
    )

    val locations = listOf(
        VillageLocation("gate", "Main Village Gate", "Game entry & Zone 01 arrival point", "(0, 0, 58)"),
        VillageLocation("square", "Village Square", "Central meeting hub with sacred banyan", "(0, 0, 0)"),
        VillageLocation("ashram", "Rishi Vedant Ashram", "First guide interaction & Mission 01", "(-28, 0, -14)"),
        VillageLocation("temple", "Ancient Temple", "Story exploration & sacred bell", "(0, 0, -44)"),
        VillageLocation("market", "Village Market", "Chandrapal's herb & supply stalls", "(30, 0, 8)"),
        VillageLocation("knowledge_house", "Knowledge House", "First learning scroll chamber", "(24, 0, -24)"),
        VillageLocation("pathway", "Village Pathway", "Stone-paved exploration loop", "150m x 150m"),
        VillageLocation("exit_gate", "Main Exit Gate", "Locked entrance to Zone 02 Forest", "(0, 0, -68)")
    )

    val characters = listOf(
        VillageCharacter("aryaveer", "Aryaveer", "Playable Hero", "Blue & golden warrior armor, tilak, waist sword, back bow"),
        VillageCharacter("rishi", "Rishi Vedant", "Guide & Teacher", "Assigns Mission 01 and introduces lost remedies"),
        VillageCharacter("rudrasen", "Maharaj Rudrasen", "Story Character", "Reveals the history of the lost ancient kingdom"),
        VillageCharacter("chandrapal", "Chandrapal", "Village Merchant", "Manages market supplies and village trade"),
        VillageCharacter("guard", "Village Guard", "Gate Protector", "Guards the locked exit gate leading toward the forest")
    )

    val assetBreakdown = listOf(
        AssetCategorySummary("Village Houses", 5, "BUILDINGS/house_*.glb", "Greybox Ready + Cloudinary Slot"),
        AssetCategorySummary("Main Temple, Ashram, Market & Gate", 4, "BUILDINGS/*.glb", "Greybox Ready + Cloudinary Slot"),
        AssetCategorySummary("Trees & Rocks", 15, "TREES/*.glb & PROPS/*.glb", "Instanced LOD Ready"),
        AssetCategorySummary("Stone Roads, Pillars, Lamps & Decor", 34, "PROPS/*.glb & TEXTURES/", "Procedural + Manifest Slot")
    )
}
