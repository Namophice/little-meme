/// 语言字形覆盖探测：用固定探针字符判断字体是否覆盖某语言（D-F13）。
///
/// 首版支持 zh / en；未知语言一律视为覆盖，不参与过滤。
abstract final class LanguageProbes {
  /// 简体中文探针：常用汉字 + 界面高频词。
  static const zhProbe = '永你世界中文简体标签表情设置导入收藏搜索预览字体语言选择全部通用恢复默认';

  /// 英文探针：字母、数字与常用标点。
  static const enProbe =
      'The quick brown fox jumps over the lazy dog 0123456789.,!?()[]';

  static bool coversLanguage(String languageCode, Set<int> codepoints) {
    if (languageCode != 'zh' && languageCode != 'en') {
      return true;
    }
    final probe = languageCode == 'zh' ? zhProbe : enProbe;
    return probe.runes.every(codepoints.contains);
  }
}
