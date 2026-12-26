package dev.tepui.android

import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.input.pointer.PointerEvent
import androidx.compose.ui.input.pointer.PointerEventPass
import androidx.compose.ui.input.pointer.PointerEventType
import androidx.compose.ui.input.pointer.PointerType
import androidx.compose.ui.input.pointer.positionChange
import androidx.compose.ui.node.ModifierNodeElement
import androidx.compose.ui.node.PointerInputModifierNode
import androidx.compose.ui.unit.IntSize

/** A scroll bar that a mouse can point at and drag. A finger goes through to the content: it can't see that a bar is there. */
internal fun Modifier.tepBarInput(onHover: (Boolean) -> Unit, onDrag: (Offset) -> Unit): Modifier = this then TepBarInput(onHover, onDrag)

private data class TepBarInput(val onHover: (Boolean) -> Unit, val onDrag: (Offset) -> Unit) : ModifierNodeElement<TepBarInputNode>() {
    override fun create() = TepBarInputNode(onHover, onDrag)
    override fun update(node: TepBarInputNode) {
        node.onHover = onHover
        node.onDrag = onDrag
    }
}

private class TepBarInputNode(var onHover: (Boolean) -> Unit, var onDrag: (Offset) -> Unit) : Modifier.Node(), PointerInputModifierNode {
    private var isDragging = false

    override fun sharePointerInputWithSiblings() = true

    override fun onPointerEvent(pointerEvent: PointerEvent, pass: PointerEventPass, bounds: IntSize) {
        val change = pointerEvent.changes.firstOrNull() ?: return
        if (pass != PointerEventPass.Initial || change.type != PointerType.Mouse) return
        when (pointerEvent.type) {
            PointerEventType.Enter -> onHover(true)
            PointerEventType.Exit -> onHover(false)
            PointerEventType.Press -> { isDragging = true; change.consume() }
            PointerEventType.Move -> if (isDragging) { onDrag(change.positionChange()); change.consume() }
            PointerEventType.Release -> if (isDragging) { isDragging = false; change.consume() }
        }
    }

    override fun onCancelPointerInput() {
        isDragging = false
        onHover(false)
    }
}
