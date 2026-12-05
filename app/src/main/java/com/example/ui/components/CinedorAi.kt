package com.example.ui.components

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.example.data.model.MediaItem

/** Retired placeholder kept only so external callers compile cleanly if referenced. */
object CinedorAi {
    var isOpen by mutableStateOf(false)
    var searcher: (suspend (String) -> List<MediaItem>)? = null
}
