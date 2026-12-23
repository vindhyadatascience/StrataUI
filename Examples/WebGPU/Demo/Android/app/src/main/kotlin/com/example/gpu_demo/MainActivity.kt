package com.example.gpu_demo

import android.os.Bundle
import dev.tepui.android.TepActivity
import dev.tepui.gpu.GpuSurface

class MainActivity : TepActivity() {
    override val libraryName = "GPUDemoBridge"
    override fun onCreate(savedInstanceState: Bundle?) {
        GpuSurface.register()
        super.onCreate(savedInstanceState)
    }
}
