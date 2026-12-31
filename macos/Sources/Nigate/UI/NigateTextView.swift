import AppKit

/// AppKit 默认把链接地址当作悬停提示。应用内的文本视图统一在创建时关闭它，
/// 不修改链接属性、点击处理、指针或无障碍信息。
class NigateTextView: NSTextView {
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        displaysLinkToolTips = false
    }

    override init(frame frameRect: NSRect, textContainer container: NSTextContainer?) {
        super.init(frame: frameRect, textContainer: container)
        displaysLinkToolTips = false
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        displaysLinkToolTips = false
    }
}
