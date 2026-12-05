package com.example.ui.components

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.FastOutSlowInEasing
import androidx.compose.animation.core.LinearEasing
import androidx.compose.animation.core.RepeatMode
import androidx.compose.animation.core.Spring
import androidx.compose.animation.core.animateFloat
import androidx.compose.animation.core.infiniteRepeatable
import androidx.compose.animation.core.rememberInfiniteTransition
import androidx.compose.animation.core.spring
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.scale
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.rotate
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.example.R
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch

/**
 * Handcrafted splash screen with orbital aurora ring, spring logo reveal,
 * clean wordmark, and smooth Cyntria progress bar.
 */
@Composable
fun CinedorSplash(onFinished: () -> Unit) {
    val logoScale = remember { Animatable(0.68f) }
    val logoAlpha = remember { Animatable(0f) }
    val wordAlpha = remember { Animatable(0f) }
    val wordOffsetY = remember { Animatable(18f) }
    val barProgress = remember { Animatable(0f) }

    val loop = rememberInfiniteTransition(label = "splash_loop")
    val orbitDeg by loop.animateFloat(
        initialValue = 0f,
        targetValue = 360f,
        animationSpec = infiniteRepeatable(tween(2600, easing = LinearEasing), RepeatMode.Restart),
        label = "orbit"
    )
    val glowPulse by loop.animateFloat(
        initialValue = 0.65f,
        targetValue = 1f,
        animationSpec = infiniteRepeatable(tween(1200, easing = FastOutSlowInEasing), RepeatMode.Reverse),
        label = "glow_pulse"
    )

    LaunchedEffect(Unit) {
        launch { logoAlpha.animateTo(1f, tween(380, easing = FastOutSlowInEasing)) }
        launch {
            logoScale.animateTo(
                1f,
                spring(dampingRatio = Spring.DampingRatioMediumBouncy, stiffness = Spring.StiffnessMediumLow)
            )
        }
        launch { barProgress.animateTo(1f, tween(1550, easing = FastOutSlowInEasing)) }
        delay(240)
        launch { wordAlpha.animateTo(1f, tween(450, easing = FastOutSlowInEasing)) }
        launch { wordOffsetY.animateTo(0f, tween(480, easing = FastOutSlowInEasing)) }
        delay(1300)
        onFinished()
    }

    Box(
        modifier = Modifier
            .fillMaxSize()
            .background(Color(0xFF070A11)),
        contentAlignment = Alignment.Center
    ) {
        // Ambient radial aurora behind logo
        Box(
            modifier = Modifier
                .size(320.dp)
                .graphicsLayer { alpha = 0.55f * glowPulse * logoAlpha.value }
                .background(
                    Brush.radialGradient(
                        listOf(
                            Color(0xFF00F2FE).copy(alpha = 0.28f),
                            Color(0xFF6366F1).copy(alpha = 0.14f),
                            Color.Transparent
                        )
                    )
                )
        )

        Column(horizontalAlignment = Alignment.CenterHorizontally) {
            Box(
                modifier = Modifier.size(164.dp),
                contentAlignment = Alignment.Center
            ) {
                Canvas(
                    modifier = Modifier
                        .fillMaxSize()
                        .graphicsLayer { alpha = 0.85f * logoAlpha.value }
                ) {
                    val strokePx = 2.6.dp.toPx()
                    rotate(orbitDeg) {
                        drawArc(
                            brush = Brush.sweepGradient(
                                listOf(
                                    Color.Transparent,
                                    Color(0xFF00F2FE).copy(alpha = 0.9f),
                                    Color(0xFF6366F1).copy(alpha = 0.55f),
                                    Color.Transparent
                                )
                            ),
                            startAngle = 0f,
                            sweepAngle = 210f,
                            useCenter = false,
                            style = Stroke(width = strokePx, cap = StrokeCap.Round)
                        )
                    }
                }
                Image(
                    painter = painterResource(id = R.drawable.cinedor_logo),
                    contentDescription = "Cyntria",
                    modifier = Modifier
                        .size(124.dp)
                        .scale(logoScale.value)
                        .alpha(logoAlpha.value)
                )
            }

            Spacer(modifier = Modifier.height(22.dp))

            Text(
                text = buildAnnotatedString {
                    withStyle(SpanStyle(fontWeight = FontWeight.Medium, color = Color.White)) { append("CYN") }
                    withStyle(SpanStyle(fontWeight = FontWeight.Black, color = Color(0xFF00F2FE))) { append("TRIA") }
                },
                style = MaterialTheme.typography.headlineMedium.copy(
                    fontSize = 29.sp,
                    letterSpacing = 3.5.sp
                ),
                modifier = Modifier
                    .graphicsLayer {
                        alpha = wordAlpha.value
                        translationY = wordOffsetY.value
                    }
            )
            Spacer(modifier = Modifier.height(6.dp))
            Text(
                text = "Movies · Series · Anime · Live",
                style = MaterialTheme.typography.bodySmall.copy(fontSize = 12.5.sp, letterSpacing = 0.4.sp),
                color = Color.White.copy(alpha = 0.52f),
                modifier = Modifier
                    .graphicsLayer {
                        alpha = wordAlpha.value
                        translationY = wordOffsetY.value
                    }
            )
        }

        // Smooth Cyntria aurora progress track
        Box(
            modifier = Modifier
                .align(Alignment.BottomCenter)
                .navigationBarsPadding()
                .padding(bottom = 48.dp)
                .width(148.dp)
                .height(3.5.dp)
                .clip(CircleShape)
                .background(Color.White.copy(alpha = 0.1f))
        ) {
            Box(
                modifier = Modifier
                    .fillMaxWidth(barProgress.value)
                    .height(3.5.dp)
                    .clip(CircleShape)
                    .background(
                        Brush.horizontalGradient(
                            listOf(Color(0xFF00F2FE), Color(0xFF38BDF8), Color(0xFFA855F7))
                        )
                    )
            )
        }
    }
}
