package com.example.ui.theme

import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.darkColorScheme
import androidx.compose.runtime.Composable

private val MateriaColorScheme = darkColorScheme(
    primary = GoldSacred,
    onPrimary = EmeraldDeep,
    primaryContainer = EmeraldContainer,
    onPrimaryContainer = GoldSoft,
    secondary = AconiteIndigo,
    onSecondary = EmeraldDeep,
    secondaryContainer = AconiteContainer,
    onSecondaryContainer = IvoryText,
    tertiary = SuccessJade,
    background = EmeraldDeep,
    onBackground = IvoryText,
    surface = EmeraldSurface,
    onSurface = IvoryText,
    surfaceVariant = EmeraldContainer,
    onSurfaceVariant = MutedSage,
    outline = OutlineBronze
)

@Composable
fun MyApplicationTheme(
    content: @Composable () -> Unit
) {
    MaterialTheme(
        colorScheme = MateriaColorScheme,
        typography = Typography,
        content = content
    )
}
