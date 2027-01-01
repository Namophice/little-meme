// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $MemesTable extends Memes with TableInfo<$MemesTable, Meme> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MemesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _fileNameMeta = const VerificationMeta(
    'fileName',
  );
  @override
  late final GeneratedColumn<String> fileName = GeneratedColumn<String>(
    'file_name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _thumbNameMeta = const VerificationMeta(
    'thumbName',
  );
  @override
  late final GeneratedColumn<String> thumbName = GeneratedColumn<String>(
    'thumb_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _contentHashMeta = const VerificationMeta(
    'contentHash',
  );
  @override
  late final GeneratedColumn<String> contentHash = GeneratedColumn<String>(
    'content_hash',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _formatMeta = const VerificationMeta('format');
  @override
  late final GeneratedColumn<String> format = GeneratedColumn<String>(
    'format',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isAnimatedMeta = const VerificationMeta(
    'isAnimated',
  );
  @override
  late final GeneratedColumn<bool> isAnimated = GeneratedColumn<bool>(
    'is_animated',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_animated" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _widthMeta = const VerificationMeta('width');
  @override
  late final GeneratedColumn<int> width = GeneratedColumn<int>(
    'width',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _heightMeta = const VerificationMeta('height');
  @override
  late final GeneratedColumn<int> height = GeneratedColumn<int>(
    'height',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _byteSizeMeta = const VerificationMeta(
    'byteSize',
  );
  @override
  late final GeneratedColumn<int> byteSize = GeneratedColumn<int>(
    'byte_size',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _importedAtMeta = const VerificationMeta(
    'importedAt',
  );
  @override
  late final GeneratedColumn<int> importedAt = GeneratedColumn<int>(
    'imported_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _favoritedAtMeta = const VerificationMeta(
    'favoritedAt',
  );
  @override
  late final GeneratedColumn<int> favoritedAt = GeneratedColumn<int>(
    'favorited_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _recordSourceMeta = const VerificationMeta(
    'recordSource',
  );
  @override
  late final GeneratedColumn<String> recordSource = GeneratedColumn<String>(
    'record_source',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sourceMarketMeta = const VerificationMeta(
    'sourceMarket',
  );
  @override
  late final GeneratedColumn<String> sourceMarket = GeneratedColumn<String>(
    'source_market',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sourceUrlMeta = const VerificationMeta(
    'sourceUrl',
  );
  @override
  late final GeneratedColumn<String> sourceUrl = GeneratedColumn<String>(
    'source_url',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _cacheLastUsedAtMeta = const VerificationMeta(
    'cacheLastUsedAt',
  );
  @override
  late final GeneratedColumn<int> cacheLastUsedAt = GeneratedColumn<int>(
    'cache_last_used_at',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    fileName,
    thumbName,
    contentHash,
    format,
    isAnimated,
    width,
    height,
    byteSize,
    importedAt,
    favoritedAt,
    recordSource,
    sourceMarket,
    sourceUrl,
    cacheLastUsedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'memes';
  @override
  VerificationContext validateIntegrity(
    Insertable<Meme> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('file_name')) {
      context.handle(
        _fileNameMeta,
        fileName.isAcceptableOrUnknown(data['file_name']!, _fileNameMeta),
      );
    } else if (isInserting) {
      context.missing(_fileNameMeta);
    }
    if (data.containsKey('thumb_name')) {
      context.handle(
        _thumbNameMeta,
        thumbName.isAcceptableOrUnknown(data['thumb_name']!, _thumbNameMeta),
      );
    }
    if (data.containsKey('content_hash')) {
      context.handle(
        _contentHashMeta,
        contentHash.isAcceptableOrUnknown(
          data['content_hash']!,
          _contentHashMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_contentHashMeta);
    }
    if (data.containsKey('format')) {
      context.handle(
        _formatMeta,
        format.isAcceptableOrUnknown(data['format']!, _formatMeta),
      );
    } else if (isInserting) {
      context.missing(_formatMeta);
    }
    if (data.containsKey('is_animated')) {
      context.handle(
        _isAnimatedMeta,
        isAnimated.isAcceptableOrUnknown(data['is_animated']!, _isAnimatedMeta),
      );
    }
    if (data.containsKey('width')) {
      context.handle(
        _widthMeta,
        width.isAcceptableOrUnknown(data['width']!, _widthMeta),
      );
    } else if (isInserting) {
      context.missing(_widthMeta);
    }
    if (data.containsKey('height')) {
      context.handle(
        _heightMeta,
        height.isAcceptableOrUnknown(data['height']!, _heightMeta),
      );
    } else if (isInserting) {
      context.missing(_heightMeta);
    }
    if (data.containsKey('byte_size')) {
      context.handle(
        _byteSizeMeta,
        byteSize.isAcceptableOrUnknown(data['byte_size']!, _byteSizeMeta),
      );
    } else if (isInserting) {
      context.missing(_byteSizeMeta);
    }
    if (data.containsKey('imported_at')) {
      context.handle(
        _importedAtMeta,
        importedAt.isAcceptableOrUnknown(data['imported_at']!, _importedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_importedAtMeta);
    }
    if (data.containsKey('favorited_at')) {
      context.handle(
        _favoritedAtMeta,
        favoritedAt.isAcceptableOrUnknown(
          data['favorited_at']!,
          _favoritedAtMeta,
        ),
      );
    }
    if (data.containsKey('record_source')) {
      context.handle(
        _recordSourceMeta,
        recordSource.isAcceptableOrUnknown(
          data['record_source']!,
          _recordSourceMeta,
        ),
      );
    }
    if (data.containsKey('source_market')) {
      context.handle(
        _sourceMarketMeta,
        sourceMarket.isAcceptableOrUnknown(
          data['source_market']!,
          _sourceMarketMeta,
        ),
      );
    }
    if (data.containsKey('source_url')) {
      context.handle(
        _sourceUrlMeta,
        sourceUrl.isAcceptableOrUnknown(data['source_url']!, _sourceUrlMeta),
      );
    }
    if (data.containsKey('cache_last_used_at')) {
      context.handle(
        _cacheLastUsedAtMeta,
        cacheLastUsedAt.isAcceptableOrUnknown(
          data['cache_last_used_at']!,
          _cacheLastUsedAtMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Meme map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Meme(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      fileName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_name'],
      )!,
      thumbName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}thumb_name'],
      ),
      contentHash: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content_hash'],
      )!,
      format: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}format'],
      )!,
      isAnimated: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_animated'],
      )!,
      width: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}width'],
      )!,
      height: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}height'],
      )!,
      byteSize: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}byte_size'],
      )!,
      importedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}imported_at'],
      )!,
      favoritedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}favorited_at'],
      ),
      recordSource: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}record_source'],
      ),
      sourceMarket: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_market'],
      ),
      sourceUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_url'],
      ),
      cacheLastUsedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}cache_last_used_at'],
      ),
    );
  }

  @override
  $MemesTable createAlias(String alias) {
    return $MemesTable(attachedDatabase, alias);
  }
}

class Meme extends DataClass implements Insertable<Meme> {
  final int id;

  /// 相对 `memes/` 的路径，如 `a1/b2/<code>.gif`。
  final String fileName;

  /// 相对 `thumbs/` 的路径；生成失败时为 NULL。
  final String? thumbName;

  /// SHA-256（小写 hex），导入去重依据。
  final String contentHash;

  /// png | jpg | webp | gif | apng
  final String format;
  final bool isAnimated;
  final int width;
  final int height;
  final int byteSize;

  /// UTC epoch millis。
  final int importedAt;

  /// NULL = 未收藏；非 NULL = 收藏时间（UTC epoch millis）。
  final int? favoritedAt;

  /// 记录来源标记（I49 / DM-I49-01）：NULL = 用户导入、对本地图库可见；
  /// 非 NULL（`search_cache`）= 在线市场搜索缓存，不进网格 / 筛选 / 计数 /
  /// 随机一张 / 备份包。存量行 NULL 即用户记录，无需回填。
  final String? recordSource;

  /// 缓存来源市场标识（I49 / DM-I49-02，如 `doutula`）；仅缓存行非空。
  /// 与 [sourceUrl] 共同构成缓存键。
  final String? sourceMarket;

  /// 缓存图片的原图地址（I49 / DM-I49-02）；仅缓存行非空。
  final String? sourceUrl;

  /// 缓存最近使用时间（I49 / DM-I49-03，UTC epoch millis）；仅缓存行非空，
  /// 供超容量淘汰时按升序取最旧。
  final int? cacheLastUsedAt;
  const Meme({
    required this.id,
    required this.fileName,
    this.thumbName,
    required this.contentHash,
    required this.format,
    required this.isAnimated,
    required this.width,
    required this.height,
    required this.byteSize,
    required this.importedAt,
    this.favoritedAt,
    this.recordSource,
    this.sourceMarket,
    this.sourceUrl,
    this.cacheLastUsedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['file_name'] = Variable<String>(fileName);
    if (!nullToAbsent || thumbName != null) {
      map['thumb_name'] = Variable<String>(thumbName);
    }
    map['content_hash'] = Variable<String>(contentHash);
    map['format'] = Variable<String>(format);
    map['is_animated'] = Variable<bool>(isAnimated);
    map['width'] = Variable<int>(width);
    map['height'] = Variable<int>(height);
    map['byte_size'] = Variable<int>(byteSize);
    map['imported_at'] = Variable<int>(importedAt);
    if (!nullToAbsent || favoritedAt != null) {
      map['favorited_at'] = Variable<int>(favoritedAt);
    }
    if (!nullToAbsent || recordSource != null) {
      map['record_source'] = Variable<String>(recordSource);
    }
    if (!nullToAbsent || sourceMarket != null) {
      map['source_market'] = Variable<String>(sourceMarket);
    }
    if (!nullToAbsent || sourceUrl != null) {
      map['source_url'] = Variable<String>(sourceUrl);
    }
    if (!nullToAbsent || cacheLastUsedAt != null) {
      map['cache_last_used_at'] = Variable<int>(cacheLastUsedAt);
    }
    return map;
  }

  MemesCompanion toCompanion(bool nullToAbsent) {
    return MemesCompanion(
      id: Value(id),
      fileName: Value(fileName),
      thumbName: thumbName == null && nullToAbsent
          ? const Value.absent()
          : Value(thumbName),
      contentHash: Value(contentHash),
      format: Value(format),
      isAnimated: Value(isAnimated),
      width: Value(width),
      height: Value(height),
      byteSize: Value(byteSize),
      importedAt: Value(importedAt),
      favoritedAt: favoritedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(favoritedAt),
      recordSource: recordSource == null && nullToAbsent
          ? const Value.absent()
          : Value(recordSource),
      sourceMarket: sourceMarket == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceMarket),
      sourceUrl: sourceUrl == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceUrl),
      cacheLastUsedAt: cacheLastUsedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(cacheLastUsedAt),
    );
  }

  factory Meme.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Meme(
      id: serializer.fromJson<int>(json['id']),
      fileName: serializer.fromJson<String>(json['fileName']),
      thumbName: serializer.fromJson<String?>(json['thumbName']),
      contentHash: serializer.fromJson<String>(json['contentHash']),
      format: serializer.fromJson<String>(json['format']),
      isAnimated: serializer.fromJson<bool>(json['isAnimated']),
      width: serializer.fromJson<int>(json['width']),
      height: serializer.fromJson<int>(json['height']),
      byteSize: serializer.fromJson<int>(json['byteSize']),
      importedAt: serializer.fromJson<int>(json['importedAt']),
      favoritedAt: serializer.fromJson<int?>(json['favoritedAt']),
      recordSource: serializer.fromJson<String?>(json['recordSource']),
      sourceMarket: serializer.fromJson<String?>(json['sourceMarket']),
      sourceUrl: serializer.fromJson<String?>(json['sourceUrl']),
      cacheLastUsedAt: serializer.fromJson<int?>(json['cacheLastUsedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'fileName': serializer.toJson<String>(fileName),
      'thumbName': serializer.toJson<String?>(thumbName),
      'contentHash': serializer.toJson<String>(contentHash),
      'format': serializer.toJson<String>(format),
      'isAnimated': serializer.toJson<bool>(isAnimated),
      'width': serializer.toJson<int>(width),
      'height': serializer.toJson<int>(height),
      'byteSize': serializer.toJson<int>(byteSize),
      'importedAt': serializer.toJson<int>(importedAt),
      'favoritedAt': serializer.toJson<int?>(favoritedAt),
      'recordSource': serializer.toJson<String?>(recordSource),
      'sourceMarket': serializer.toJson<String?>(sourceMarket),
      'sourceUrl': serializer.toJson<String?>(sourceUrl),
      'cacheLastUsedAt': serializer.toJson<int?>(cacheLastUsedAt),
    };
  }

  Meme copyWith({
    int? id,
    String? fileName,
    Value<String?> thumbName = const Value.absent(),
    String? contentHash,
    String? format,
    bool? isAnimated,
    int? width,
    int? height,
    int? byteSize,
    int? importedAt,
    Value<int?> favoritedAt = const Value.absent(),
    Value<String?> recordSource = const Value.absent(),
    Value<String?> sourceMarket = const Value.absent(),
    Value<String?> sourceUrl = const Value.absent(),
    Value<int?> cacheLastUsedAt = const Value.absent(),
  }) => Meme(
    id: id ?? this.id,
    fileName: fileName ?? this.fileName,
    thumbName: thumbName.present ? thumbName.value : this.thumbName,
    contentHash: contentHash ?? this.contentHash,
    format: format ?? this.format,
    isAnimated: isAnimated ?? this.isAnimated,
    width: width ?? this.width,
    height: height ?? this.height,
    byteSize: byteSize ?? this.byteSize,
    importedAt: importedAt ?? this.importedAt,
    favoritedAt: favoritedAt.present ? favoritedAt.value : this.favoritedAt,
    recordSource: recordSource.present ? recordSource.value : this.recordSource,
    sourceMarket: sourceMarket.present ? sourceMarket.value : this.sourceMarket,
    sourceUrl: sourceUrl.present ? sourceUrl.value : this.sourceUrl,
    cacheLastUsedAt: cacheLastUsedAt.present
        ? cacheLastUsedAt.value
        : this.cacheLastUsedAt,
  );
  Meme copyWithCompanion(MemesCompanion data) {
    return Meme(
      id: data.id.present ? data.id.value : this.id,
      fileName: data.fileName.present ? data.fileName.value : this.fileName,
      thumbName: data.thumbName.present ? data.thumbName.value : this.thumbName,
      contentHash: data.contentHash.present
          ? data.contentHash.value
          : this.contentHash,
      format: data.format.present ? data.format.value : this.format,
      isAnimated: data.isAnimated.present
          ? data.isAnimated.value
          : this.isAnimated,
      width: data.width.present ? data.width.value : this.width,
      height: data.height.present ? data.height.value : this.height,
      byteSize: data.byteSize.present ? data.byteSize.value : this.byteSize,
      importedAt: data.importedAt.present
          ? data.importedAt.value
          : this.importedAt,
      favoritedAt: data.favoritedAt.present
          ? data.favoritedAt.value
          : this.favoritedAt,
      recordSource: data.recordSource.present
          ? data.recordSource.value
          : this.recordSource,
      sourceMarket: data.sourceMarket.present
          ? data.sourceMarket.value
          : this.sourceMarket,
      sourceUrl: data.sourceUrl.present ? data.sourceUrl.value : this.sourceUrl,
      cacheLastUsedAt: data.cacheLastUsedAt.present
          ? data.cacheLastUsedAt.value
          : this.cacheLastUsedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Meme(')
          ..write('id: $id, ')
          ..write('fileName: $fileName, ')
          ..write('thumbName: $thumbName, ')
          ..write('contentHash: $contentHash, ')
          ..write('format: $format, ')
          ..write('isAnimated: $isAnimated, ')
          ..write('width: $width, ')
          ..write('height: $height, ')
          ..write('byteSize: $byteSize, ')
          ..write('importedAt: $importedAt, ')
          ..write('favoritedAt: $favoritedAt, ')
          ..write('recordSource: $recordSource, ')
          ..write('sourceMarket: $sourceMarket, ')
          ..write('sourceUrl: $sourceUrl, ')
          ..write('cacheLastUsedAt: $cacheLastUsedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    fileName,
    thumbName,
    contentHash,
    format,
    isAnimated,
    width,
    height,
    byteSize,
    importedAt,
    favoritedAt,
    recordSource,
    sourceMarket,
    sourceUrl,
    cacheLastUsedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Meme &&
          other.id == this.id &&
          other.fileName == this.fileName &&
          other.thumbName == this.thumbName &&
          other.contentHash == this.contentHash &&
          other.format == this.format &&
          other.isAnimated == this.isAnimated &&
          other.width == this.width &&
          other.height == this.height &&
          other.byteSize == this.byteSize &&
          other.importedAt == this.importedAt &&
          other.favoritedAt == this.favoritedAt &&
          other.recordSource == this.recordSource &&
          other.sourceMarket == this.sourceMarket &&
          other.sourceUrl == this.sourceUrl &&
          other.cacheLastUsedAt == this.cacheLastUsedAt);
}

class MemesCompanion extends UpdateCompanion<Meme> {
  final Value<int> id;
  final Value<String> fileName;
  final Value<String?> thumbName;
  final Value<String> contentHash;
  final Value<String> format;
  final Value<bool> isAnimated;
  final Value<int> width;
  final Value<int> height;
  final Value<int> byteSize;
  final Value<int> importedAt;
  final Value<int?> favoritedAt;
  final Value<String?> recordSource;
  final Value<String?> sourceMarket;
  final Value<String?> sourceUrl;
  final Value<int?> cacheLastUsedAt;
  const MemesCompanion({
    this.id = const Value.absent(),
    this.fileName = const Value.absent(),
    this.thumbName = const Value.absent(),
    this.contentHash = const Value.absent(),
    this.format = const Value.absent(),
    this.isAnimated = const Value.absent(),
    this.width = const Value.absent(),
    this.height = const Value.absent(),
    this.byteSize = const Value.absent(),
    this.importedAt = const Value.absent(),
    this.favoritedAt = const Value.absent(),
    this.recordSource = const Value.absent(),
    this.sourceMarket = const Value.absent(),
    this.sourceUrl = const Value.absent(),
    this.cacheLastUsedAt = const Value.absent(),
  });
  MemesCompanion.insert({
    this.id = const Value.absent(),
    required String fileName,
    this.thumbName = const Value.absent(),
    required String contentHash,
    required String format,
    this.isAnimated = const Value.absent(),
    required int width,
    required int height,
    required int byteSize,
    required int importedAt,
    this.favoritedAt = const Value.absent(),
    this.recordSource = const Value.absent(),
    this.sourceMarket = const Value.absent(),
    this.sourceUrl = const Value.absent(),
    this.cacheLastUsedAt = const Value.absent(),
  }) : fileName = Value(fileName),
       contentHash = Value(contentHash),
       format = Value(format),
       width = Value(width),
       height = Value(height),
       byteSize = Value(byteSize),
       importedAt = Value(importedAt);
  static Insertable<Meme> custom({
    Expression<int>? id,
    Expression<String>? fileName,
    Expression<String>? thumbName,
    Expression<String>? contentHash,
    Expression<String>? format,
    Expression<bool>? isAnimated,
    Expression<int>? width,
    Expression<int>? height,
    Expression<int>? byteSize,
    Expression<int>? importedAt,
    Expression<int>? favoritedAt,
    Expression<String>? recordSource,
    Expression<String>? sourceMarket,
    Expression<String>? sourceUrl,
    Expression<int>? cacheLastUsedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (fileName != null) 'file_name': fileName,
      if (thumbName != null) 'thumb_name': thumbName,
      if (contentHash != null) 'content_hash': contentHash,
      if (format != null) 'format': format,
      if (isAnimated != null) 'is_animated': isAnimated,
      if (width != null) 'width': width,
      if (height != null) 'height': height,
      if (byteSize != null) 'byte_size': byteSize,
      if (importedAt != null) 'imported_at': importedAt,
      if (favoritedAt != null) 'favorited_at': favoritedAt,
      if (recordSource != null) 'record_source': recordSource,
      if (sourceMarket != null) 'source_market': sourceMarket,
      if (sourceUrl != null) 'source_url': sourceUrl,
      if (cacheLastUsedAt != null) 'cache_last_used_at': cacheLastUsedAt,
    });
  }

  MemesCompanion copyWith({
    Value<int>? id,
    Value<String>? fileName,
    Value<String?>? thumbName,
    Value<String>? contentHash,
    Value<String>? format,
    Value<bool>? isAnimated,
    Value<int>? width,
    Value<int>? height,
    Value<int>? byteSize,
    Value<int>? importedAt,
    Value<int?>? favoritedAt,
    Value<String?>? recordSource,
    Value<String?>? sourceMarket,
    Value<String?>? sourceUrl,
    Value<int?>? cacheLastUsedAt,
  }) {
    return MemesCompanion(
      id: id ?? this.id,
      fileName: fileName ?? this.fileName,
      thumbName: thumbName ?? this.thumbName,
      contentHash: contentHash ?? this.contentHash,
      format: format ?? this.format,
      isAnimated: isAnimated ?? this.isAnimated,
      width: width ?? this.width,
      height: height ?? this.height,
      byteSize: byteSize ?? this.byteSize,
      importedAt: importedAt ?? this.importedAt,
      favoritedAt: favoritedAt ?? this.favoritedAt,
      recordSource: recordSource ?? this.recordSource,
      sourceMarket: sourceMarket ?? this.sourceMarket,
      sourceUrl: sourceUrl ?? this.sourceUrl,
      cacheLastUsedAt: cacheLastUsedAt ?? this.cacheLastUsedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (fileName.present) {
      map['file_name'] = Variable<String>(fileName.value);
    }
    if (thumbName.present) {
      map['thumb_name'] = Variable<String>(thumbName.value);
    }
    if (contentHash.present) {
      map['content_hash'] = Variable<String>(contentHash.value);
    }
    if (format.present) {
      map['format'] = Variable<String>(format.value);
    }
    if (isAnimated.present) {
      map['is_animated'] = Variable<bool>(isAnimated.value);
    }
    if (width.present) {
      map['width'] = Variable<int>(width.value);
    }
    if (height.present) {
      map['height'] = Variable<int>(height.value);
    }
    if (byteSize.present) {
      map['byte_size'] = Variable<int>(byteSize.value);
    }
    if (importedAt.present) {
      map['imported_at'] = Variable<int>(importedAt.value);
    }
    if (favoritedAt.present) {
      map['favorited_at'] = Variable<int>(favoritedAt.value);
    }
    if (recordSource.present) {
      map['record_source'] = Variable<String>(recordSource.value);
    }
    if (sourceMarket.present) {
      map['source_market'] = Variable<String>(sourceMarket.value);
    }
    if (sourceUrl.present) {
      map['source_url'] = Variable<String>(sourceUrl.value);
    }
    if (cacheLastUsedAt.present) {
      map['cache_last_used_at'] = Variable<int>(cacheLastUsedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MemesCompanion(')
          ..write('id: $id, ')
          ..write('fileName: $fileName, ')
          ..write('thumbName: $thumbName, ')
          ..write('contentHash: $contentHash, ')
          ..write('format: $format, ')
          ..write('isAnimated: $isAnimated, ')
          ..write('width: $width, ')
          ..write('height: $height, ')
          ..write('byteSize: $byteSize, ')
          ..write('importedAt: $importedAt, ')
          ..write('favoritedAt: $favoritedAt, ')
          ..write('recordSource: $recordSource, ')
          ..write('sourceMarket: $sourceMarket, ')
          ..write('sourceUrl: $sourceUrl, ')
          ..write('cacheLastUsedAt: $cacheLastUsedAt')
          ..write(')'))
        .toString();
  }
}

class $TagsTable extends Tags with TableInfo<$TagsTable, Tag> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TagsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    additionalChecks: GeneratedColumn.checkTextLength(
      minTextLength: 1,
      maxTextLength: 64,
    ),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways('UNIQUE'),
  );
  static const VerificationMeta _colorMeta = const VerificationMeta('color');
  @override
  late final GeneratedColumn<int> color = GeneratedColumn<int>(
    'color',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<int> createdAt = GeneratedColumn<int>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, name, color, createdAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'tags';
  @override
  VerificationContext validateIntegrity(
    Insertable<Tag> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('color')) {
      context.handle(
        _colorMeta,
        color.isAcceptableOrUnknown(data['color']!, _colorMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Tag map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Tag(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      color: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}color'],
      ),
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at'],
      )!,
    );
  }

  @override
  $TagsTable createAlias(String alias) {
    return $TagsTable(attachedDatabase, alias);
  }
}

class Tag extends DataClass implements Insertable<Tag> {
  final int id;
  final String name;

  /// ARGB；NULL = 未设置颜色。
  final int? color;
  final int createdAt;
  const Tag({
    required this.id,
    required this.name,
    this.color,
    required this.createdAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || color != null) {
      map['color'] = Variable<int>(color);
    }
    map['created_at'] = Variable<int>(createdAt);
    return map;
  }

  TagsCompanion toCompanion(bool nullToAbsent) {
    return TagsCompanion(
      id: Value(id),
      name: Value(name),
      color: color == null && nullToAbsent
          ? const Value.absent()
          : Value(color),
      createdAt: Value(createdAt),
    );
  }

  factory Tag.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Tag(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      color: serializer.fromJson<int?>(json['color']),
      createdAt: serializer.fromJson<int>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'color': serializer.toJson<int?>(color),
      'createdAt': serializer.toJson<int>(createdAt),
    };
  }

  Tag copyWith({
    int? id,
    String? name,
    Value<int?> color = const Value.absent(),
    int? createdAt,
  }) => Tag(
    id: id ?? this.id,
    name: name ?? this.name,
    color: color.present ? color.value : this.color,
    createdAt: createdAt ?? this.createdAt,
  );
  Tag copyWithCompanion(TagsCompanion data) {
    return Tag(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      color: data.color.present ? data.color.value : this.color,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Tag(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('color: $color, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, color, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Tag &&
          other.id == this.id &&
          other.name == this.name &&
          other.color == this.color &&
          other.createdAt == this.createdAt);
}

class TagsCompanion extends UpdateCompanion<Tag> {
  final Value<int> id;
  final Value<String> name;
  final Value<int?> color;
  final Value<int> createdAt;
  const TagsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.color = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  TagsCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    this.color = const Value.absent(),
    required int createdAt,
  }) : name = Value(name),
       createdAt = Value(createdAt);
  static Insertable<Tag> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<int>? color,
    Expression<int>? createdAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (color != null) 'color': color,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  TagsCompanion copyWith({
    Value<int>? id,
    Value<String>? name,
    Value<int?>? color,
    Value<int>? createdAt,
  }) {
    return TagsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      color: color ?? this.color,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (color.present) {
      map['color'] = Variable<int>(color.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<int>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TagsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('color: $color, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

class $MemeTagsTable extends MemeTags with TableInfo<$MemeTagsTable, MemeTag> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MemeTagsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _memeIdMeta = const VerificationMeta('memeId');
  @override
  late final GeneratedColumn<int> memeId = GeneratedColumn<int>(
    'meme_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES memes (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _tagIdMeta = const VerificationMeta('tagId');
  @override
  late final GeneratedColumn<int> tagId = GeneratedColumn<int>(
    'tag_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES tags (id) ON DELETE CASCADE',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [memeId, tagId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'meme_tags';
  @override
  VerificationContext validateIntegrity(
    Insertable<MemeTag> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('meme_id')) {
      context.handle(
        _memeIdMeta,
        memeId.isAcceptableOrUnknown(data['meme_id']!, _memeIdMeta),
      );
    } else if (isInserting) {
      context.missing(_memeIdMeta);
    }
    if (data.containsKey('tag_id')) {
      context.handle(
        _tagIdMeta,
        tagId.isAcceptableOrUnknown(data['tag_id']!, _tagIdMeta),
      );
    } else if (isInserting) {
      context.missing(_tagIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {memeId, tagId};
  @override
  MemeTag map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MemeTag(
      memeId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}meme_id'],
      )!,
      tagId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}tag_id'],
      )!,
    );
  }

  @override
  $MemeTagsTable createAlias(String alias) {
    return $MemeTagsTable(attachedDatabase, alias);
  }
}

class MemeTag extends DataClass implements Insertable<MemeTag> {
  final int memeId;
  final int tagId;
  const MemeTag({required this.memeId, required this.tagId});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['meme_id'] = Variable<int>(memeId);
    map['tag_id'] = Variable<int>(tagId);
    return map;
  }

  MemeTagsCompanion toCompanion(bool nullToAbsent) {
    return MemeTagsCompanion(memeId: Value(memeId), tagId: Value(tagId));
  }

  factory MemeTag.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MemeTag(
      memeId: serializer.fromJson<int>(json['memeId']),
      tagId: serializer.fromJson<int>(json['tagId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'memeId': serializer.toJson<int>(memeId),
      'tagId': serializer.toJson<int>(tagId),
    };
  }

  MemeTag copyWith({int? memeId, int? tagId}) =>
      MemeTag(memeId: memeId ?? this.memeId, tagId: tagId ?? this.tagId);
  MemeTag copyWithCompanion(MemeTagsCompanion data) {
    return MemeTag(
      memeId: data.memeId.present ? data.memeId.value : this.memeId,
      tagId: data.tagId.present ? data.tagId.value : this.tagId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MemeTag(')
          ..write('memeId: $memeId, ')
          ..write('tagId: $tagId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(memeId, tagId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MemeTag &&
          other.memeId == this.memeId &&
          other.tagId == this.tagId);
}

class MemeTagsCompanion extends UpdateCompanion<MemeTag> {
  final Value<int> memeId;
  final Value<int> tagId;
  final Value<int> rowid;
  const MemeTagsCompanion({
    this.memeId = const Value.absent(),
    this.tagId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MemeTagsCompanion.insert({
    required int memeId,
    required int tagId,
    this.rowid = const Value.absent(),
  }) : memeId = Value(memeId),
       tagId = Value(tagId);
  static Insertable<MemeTag> custom({
    Expression<int>? memeId,
    Expression<int>? tagId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (memeId != null) 'meme_id': memeId,
      if (tagId != null) 'tag_id': tagId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MemeTagsCompanion copyWith({
    Value<int>? memeId,
    Value<int>? tagId,
    Value<int>? rowid,
  }) {
    return MemeTagsCompanion(
      memeId: memeId ?? this.memeId,
      tagId: tagId ?? this.tagId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (memeId.present) {
      map['meme_id'] = Variable<int>(memeId.value);
    }
    if (tagId.present) {
      map['tag_id'] = Variable<int>(tagId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MemeTagsCompanion(')
          ..write('memeId: $memeId, ')
          ..write('tagId: $tagId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AppMetaEntriesTable extends AppMetaEntries
    with TableInfo<$AppMetaEntriesTable, AppMetaEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AppMetaEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'app_meta';
  @override
  VerificationContext validateIntegrity(
    Insertable<AppMetaEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  AppMetaEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AppMetaEntry(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $AppMetaEntriesTable createAlias(String alias) {
    return $AppMetaEntriesTable(attachedDatabase, alias);
  }
}

class AppMetaEntry extends DataClass implements Insertable<AppMetaEntry> {
  final String key;
  final String value;
  const AppMetaEntry({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  AppMetaEntriesCompanion toCompanion(bool nullToAbsent) {
    return AppMetaEntriesCompanion(key: Value(key), value: Value(value));
  }

  factory AppMetaEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AppMetaEntry(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  AppMetaEntry copyWith({String? key, String? value}) =>
      AppMetaEntry(key: key ?? this.key, value: value ?? this.value);
  AppMetaEntry copyWithCompanion(AppMetaEntriesCompanion data) {
    return AppMetaEntry(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AppMetaEntry(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AppMetaEntry &&
          other.key == this.key &&
          other.value == this.value);
}

class AppMetaEntriesCompanion extends UpdateCompanion<AppMetaEntry> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const AppMetaEntriesCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AppMetaEntriesCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<AppMetaEntry> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AppMetaEntriesCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return AppMetaEntriesCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AppMetaEntriesCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $MemesTable memes = $MemesTable(this);
  late final $TagsTable tags = $TagsTable(this);
  late final $MemeTagsTable memeTags = $MemeTagsTable(this);
  late final $AppMetaEntriesTable appMetaEntries = $AppMetaEntriesTable(this);
  late final Index idxMemesCacheKey = Index(
    'idx_memes_cache_key',
    'CREATE INDEX idx_memes_cache_key ON memes (source_market, source_url)',
  );
  late final MemeDao memeDao = MemeDao(this as AppDatabase);
  late final TagDao tagDao = TagDao(this as AppDatabase);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    memes,
    tags,
    memeTags,
    appMetaEntries,
    idxMemesCacheKey,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'memes',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('meme_tags', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'tags',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('meme_tags', kind: UpdateKind.delete)],
    ),
  ]);
}

typedef $$MemesTableCreateCompanionBuilder = MemesCompanion Function({
  Value<int> id,
  required String fileName,
  Value<String?> thumbName,
  required String contentHash,
  required String format,
  Value<bool> isAnimated,
  required int width,
  required int height,
  required int byteSize,
  required int importedAt,
  Value<int?> favoritedAt,
  Value<String?> recordSource,
  Value<String?> sourceMarket,
  Value<String?> sourceUrl,
  Value<int?> cacheLastUsedAt,
});
typedef $$MemesTableUpdateCompanionBuilder = MemesCompanion Function({
  Value<int> id,
  Value<String> fileName,
  Value<String?> thumbName,
  Value<String> contentHash,
  Value<String> format,
  Value<bool> isAnimated,
  Value<int> width,
  Value<int> height,
  Value<int> byteSize,
  Value<int> importedAt,
  Value<int?> favoritedAt,
  Value<String?> recordSource,
  Value<String?> sourceMarket,
  Value<String?> sourceUrl,
  Value<int?> cacheLastUsedAt,
});

final class $$MemesTableReferences
    extends BaseReferences<_$AppDatabase, $MemesTable, Meme> {
  $$MemesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$MemeTagsTable, List<MemeTag>> _memeTagsRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.memeTags,
    aliasName: 'memes__id__meme_tags__meme_id',
  );

  $$MemeTagsTableProcessedTableManager get memeTagsRefs {
    final manager = $$MemeTagsTableTableManager(
      $_db,
      $_db.memeTags,
    ).filter((f) => f.memeId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_memeTagsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$MemesTableFilterComposer extends Composer<_$AppDatabase, $MemesTable> {
  $$MemesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fileName => $composableBuilder(
    column: $table.fileName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get thumbName => $composableBuilder(
    column: $table.thumbName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get contentHash => $composableBuilder(
    column: $table.contentHash,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get format => $composableBuilder(
    column: $table.format,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isAnimated => $composableBuilder(
    column: $table.isAnimated,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get width => $composableBuilder(
    column: $table.width,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get height => $composableBuilder(
    column: $table.height,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get byteSize => $composableBuilder(
    column: $table.byteSize,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get importedAt => $composableBuilder(
    column: $table.importedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get favoritedAt => $composableBuilder(
    column: $table.favoritedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get recordSource => $composableBuilder(
    column: $table.recordSource,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceMarket => $composableBuilder(
    column: $table.sourceMarket,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourceUrl => $composableBuilder(
    column: $table.sourceUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get cacheLastUsedAt => $composableBuilder(
    column: $table.cacheLastUsedAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> memeTagsRefs(
    Expression<bool> Function($$MemeTagsTableFilterComposer f) f,
  ) {
    final $$MemeTagsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.memeTags,
      getReferencedColumn: (t) => t.memeId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MemeTagsTableFilterComposer(
            $db: $db,
            $table: $db.memeTags,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$MemesTableOrderingComposer
    extends Composer<_$AppDatabase, $MemesTable> {
  $$MemesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fileName => $composableBuilder(
    column: $table.fileName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get thumbName => $composableBuilder(
    column: $table.thumbName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get contentHash => $composableBuilder(
    column: $table.contentHash,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get format => $composableBuilder(
    column: $table.format,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isAnimated => $composableBuilder(
    column: $table.isAnimated,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get width => $composableBuilder(
    column: $table.width,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get height => $composableBuilder(
    column: $table.height,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get byteSize => $composableBuilder(
    column: $table.byteSize,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get importedAt => $composableBuilder(
    column: $table.importedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get favoritedAt => $composableBuilder(
    column: $table.favoritedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get recordSource => $composableBuilder(
    column: $table.recordSource,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceMarket => $composableBuilder(
    column: $table.sourceMarket,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourceUrl => $composableBuilder(
    column: $table.sourceUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get cacheLastUsedAt => $composableBuilder(
    column: $table.cacheLastUsedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MemesTableAnnotationComposer
    extends Composer<_$AppDatabase, $MemesTable> {
  $$MemesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get fileName =>
      $composableBuilder(column: $table.fileName, builder: (column) => column);

  GeneratedColumn<String> get thumbName =>
      $composableBuilder(column: $table.thumbName, builder: (column) => column);

  GeneratedColumn<String> get contentHash => $composableBuilder(
    column: $table.contentHash,
    builder: (column) => column,
  );

  GeneratedColumn<String> get format =>
      $composableBuilder(column: $table.format, builder: (column) => column);

  GeneratedColumn<bool> get isAnimated => $composableBuilder(
    column: $table.isAnimated,
    builder: (column) => column,
  );

  GeneratedColumn<int> get width =>
      $composableBuilder(column: $table.width, builder: (column) => column);

  GeneratedColumn<int> get height =>
      $composableBuilder(column: $table.height, builder: (column) => column);

  GeneratedColumn<int> get byteSize =>
      $composableBuilder(column: $table.byteSize, builder: (column) => column);

  GeneratedColumn<int> get importedAt => $composableBuilder(
    column: $table.importedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get favoritedAt => $composableBuilder(
    column: $table.favoritedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get recordSource => $composableBuilder(
    column: $table.recordSource,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sourceMarket => $composableBuilder(
    column: $table.sourceMarket,
    builder: (column) => column,
  );

  GeneratedColumn<String> get sourceUrl =>
      $composableBuilder(column: $table.sourceUrl, builder: (column) => column);

  GeneratedColumn<int> get cacheLastUsedAt => $composableBuilder(
    column: $table.cacheLastUsedAt,
    builder: (column) => column,
  );

  Expression<T> memeTagsRefs<T extends Object>(
    Expression<T> Function($$MemeTagsTableAnnotationComposer a) f,
  ) {
    final $$MemeTagsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.memeTags,
      getReferencedColumn: (t) => t.memeId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MemeTagsTableAnnotationComposer(
            $db: $db,
            $table: $db.memeTags,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$MemesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $MemesTable,
          Meme,
          $$MemesTableFilterComposer,
          $$MemesTableOrderingComposer,
          $$MemesTableAnnotationComposer,
          $$MemesTableCreateCompanionBuilder,
          $$MemesTableUpdateCompanionBuilder,
          (Meme, $$MemesTableReferences),
          Meme,
          PrefetchHooks Function({bool memeTagsRefs})
        > {
  $$MemesTableTableManager(_$AppDatabase db, $MemesTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MemesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MemesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MemesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> fileName = const Value.absent(),
                Value<String?> thumbName = const Value.absent(),
                Value<String> contentHash = const Value.absent(),
                Value<String> format = const Value.absent(),
                Value<bool> isAnimated = const Value.absent(),
                Value<int> width = const Value.absent(),
                Value<int> height = const Value.absent(),
                Value<int> byteSize = const Value.absent(),
                Value<int> importedAt = const Value.absent(),
                Value<int?> favoritedAt = const Value.absent(),
                Value<String?> recordSource = const Value.absent(),
                Value<String?> sourceMarket = const Value.absent(),
                Value<String?> sourceUrl = const Value.absent(),
                Value<int?> cacheLastUsedAt = const Value.absent(),
              }) => MemesCompanion(
                id: id,
                fileName: fileName,
                thumbName: thumbName,
                contentHash: contentHash,
                format: format,
                isAnimated: isAnimated,
                width: width,
                height: height,
                byteSize: byteSize,
                importedAt: importedAt,
                favoritedAt: favoritedAt,
                recordSource: recordSource,
                sourceMarket: sourceMarket,
                sourceUrl: sourceUrl,
                cacheLastUsedAt: cacheLastUsedAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String fileName,
                Value<String?> thumbName = const Value.absent(),
                required String contentHash,
                required String format,
                Value<bool> isAnimated = const Value.absent(),
                required int width,
                required int height,
                required int byteSize,
                required int importedAt,
                Value<int?> favoritedAt = const Value.absent(),
                Value<String?> recordSource = const Value.absent(),
                Value<String?> sourceMarket = const Value.absent(),
                Value<String?> sourceUrl = const Value.absent(),
                Value<int?> cacheLastUsedAt = const Value.absent(),
              }) => MemesCompanion.insert(
                id: id,
                fileName: fileName,
                thumbName: thumbName,
                contentHash: contentHash,
                format: format,
                isAnimated: isAnimated,
                width: width,
                height: height,
                byteSize: byteSize,
                importedAt: importedAt,
                favoritedAt: favoritedAt,
                recordSource: recordSource,
                sourceMarket: sourceMarket,
                sourceUrl: sourceUrl,
                cacheLastUsedAt: cacheLastUsedAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MemesTable, Meme>(table),
                  $$MemesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({memeTagsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (memeTagsRefs) db.memeTags],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (memeTagsRefs)
                    await $_getPrefetchedDataByColumns<
                      Meme,
                      $MemesTable,
                      MemeTag,
                      $MemeTagsTable
                    >(
                      currentTable: table,
                      referencedTable: $$MemesTableReferences
                          ._memeTagsRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$MemesTableReferences(db, table, p0).memeTagsRefs,
                      currentColumn: 'id',
                      referencedColumn: 'meme_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$MemesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $MemesTable,
      Meme,
      $$MemesTableFilterComposer,
      $$MemesTableOrderingComposer,
      $$MemesTableAnnotationComposer,
      $$MemesTableCreateCompanionBuilder,
      $$MemesTableUpdateCompanionBuilder,
      (Meme, $$MemesTableReferences),
      Meme,
      PrefetchHooks Function({bool memeTagsRefs})
    >;
typedef $$TagsTableCreateCompanionBuilder = TagsCompanion Function({
  Value<int> id,
  required String name,
  Value<int?> color,
  required int createdAt,
});
typedef $$TagsTableUpdateCompanionBuilder = TagsCompanion Function({
  Value<int> id,
  Value<String> name,
  Value<int?> color,
  Value<int> createdAt,
});

final class $$TagsTableReferences
    extends BaseReferences<_$AppDatabase, $TagsTable, Tag> {
  $$TagsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$MemeTagsTable, List<MemeTag>> _memeTagsRefsTable(
    _$AppDatabase db,
  ) => MultiTypedResultKey.fromTable(
    db.memeTags,
    aliasName: 'tags__id__meme_tags__tag_id',
  );

  $$MemeTagsTableProcessedTableManager get memeTagsRefs {
    final manager = $$MemeTagsTableTableManager(
      $_db,
      $_db.memeTags,
    ).filter((f) => f.tagId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_memeTagsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$TagsTableFilterComposer extends Composer<_$AppDatabase, $TagsTable> {
  $$TagsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> memeTagsRefs(
    Expression<bool> Function($$MemeTagsTableFilterComposer f) f,
  ) {
    final $$MemeTagsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.memeTags,
      getReferencedColumn: (t) => t.tagId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MemeTagsTableFilterComposer(
            $db: $db,
            $table: $db.memeTags,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$TagsTableOrderingComposer extends Composer<_$AppDatabase, $TagsTable> {
  $$TagsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get color => $composableBuilder(
    column: $table.color,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TagsTableAnnotationComposer
    extends Composer<_$AppDatabase, $TagsTable> {
  $$TagsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get color =>
      $composableBuilder(column: $table.color, builder: (column) => column);

  GeneratedColumn<int> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  Expression<T> memeTagsRefs<T extends Object>(
    Expression<T> Function($$MemeTagsTableAnnotationComposer a) f,
  ) {
    final $$MemeTagsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.memeTags,
      getReferencedColumn: (t) => t.tagId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MemeTagsTableAnnotationComposer(
            $db: $db,
            $table: $db.memeTags,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$TagsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TagsTable,
          Tag,
          $$TagsTableFilterComposer,
          $$TagsTableOrderingComposer,
          $$TagsTableAnnotationComposer,
          $$TagsTableCreateCompanionBuilder,
          $$TagsTableUpdateCompanionBuilder,
          (Tag, $$TagsTableReferences),
          Tag,
          PrefetchHooks Function({bool memeTagsRefs})
        > {
  $$TagsTableTableManager(_$AppDatabase db, $TagsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TagsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TagsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TagsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int?> color = const Value.absent(),
                Value<int> createdAt = const Value.absent(),
              }) => TagsCompanion(
                id: id,
                name: name,
                color: color,
                createdAt: createdAt,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String name,
                Value<int?> color = const Value.absent(),
                required int createdAt,
              }) => TagsCompanion.insert(
                id: id,
                name: name,
                color: color,
                createdAt: createdAt,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TagsTable, Tag>(table),
                  $$TagsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({memeTagsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (memeTagsRefs) db.memeTags],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (memeTagsRefs)
                    await $_getPrefetchedDataByColumns<
                      Tag,
                      $TagsTable,
                      MemeTag,
                      $MemeTagsTable
                    >(
                      currentTable: table,
                      referencedTable: $$TagsTableReferences._memeTagsRefsTable(
                        db,
                      ),
                      managerFromTypedResult: (p0) =>
                          $$TagsTableReferences(db, table, p0).memeTagsRefs,
                      currentColumn: 'id',
                      referencedColumn: 'tag_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$TagsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TagsTable,
      Tag,
      $$TagsTableFilterComposer,
      $$TagsTableOrderingComposer,
      $$TagsTableAnnotationComposer,
      $$TagsTableCreateCompanionBuilder,
      $$TagsTableUpdateCompanionBuilder,
      (Tag, $$TagsTableReferences),
      Tag,
      PrefetchHooks Function({bool memeTagsRefs})
    >;
typedef $$MemeTagsTableCreateCompanionBuilder = MemeTagsCompanion Function({
  required int memeId,
  required int tagId,
  Value<int> rowid,
});
typedef $$MemeTagsTableUpdateCompanionBuilder = MemeTagsCompanion Function({
  Value<int> memeId,
  Value<int> tagId,
  Value<int> rowid,
});

final class $$MemeTagsTableReferences
    extends BaseReferences<_$AppDatabase, $MemeTagsTable, MemeTag> {
  $$MemeTagsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $MemesTable _memeIdTable(_$AppDatabase db) =>
      db.memes.createAlias('meme_tags__meme_id__memes__id');

  $$MemesTableProcessedTableManager get memeId {
    final $_column = $_itemColumn<int>('meme_id')!;

    final manager = $$MemesTableTableManager(
      $_db,
      $_db.memes,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_memeIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $TagsTable _tagIdTable(_$AppDatabase db) =>
      db.tags.createAlias('meme_tags__tag_id__tags__id');

  $$TagsTableProcessedTableManager get tagId {
    final $_column = $_itemColumn<int>('tag_id')!;

    final manager = $$TagsTableTableManager(
      $_db,
      $_db.tags,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_tagIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$MemeTagsTableFilterComposer
    extends Composer<_$AppDatabase, $MemeTagsTable> {
  $$MemeTagsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  $$MemesTableFilterComposer get memeId {
    final $$MemesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.memeId,
      referencedTable: $db.memes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MemesTableFilterComposer(
            $db: $db,
            $table: $db.memes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$TagsTableFilterComposer get tagId {
    final $$TagsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.tagId,
      referencedTable: $db.tags,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TagsTableFilterComposer(
            $db: $db,
            $table: $db.tags,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$MemeTagsTableOrderingComposer
    extends Composer<_$AppDatabase, $MemeTagsTable> {
  $$MemeTagsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  $$MemesTableOrderingComposer get memeId {
    final $$MemesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.memeId,
      referencedTable: $db.memes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MemesTableOrderingComposer(
            $db: $db,
            $table: $db.memes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$TagsTableOrderingComposer get tagId {
    final $$TagsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.tagId,
      referencedTable: $db.tags,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TagsTableOrderingComposer(
            $db: $db,
            $table: $db.tags,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$MemeTagsTableAnnotationComposer
    extends Composer<_$AppDatabase, $MemeTagsTable> {
  $$MemeTagsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  $$MemesTableAnnotationComposer get memeId {
    final $$MemesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.memeId,
      referencedTable: $db.memes,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$MemesTableAnnotationComposer(
            $db: $db,
            $table: $db.memes,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$TagsTableAnnotationComposer get tagId {
    final $$TagsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.tagId,
      referencedTable: $db.tags,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$TagsTableAnnotationComposer(
            $db: $db,
            $table: $db.tags,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$MemeTagsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $MemeTagsTable,
          MemeTag,
          $$MemeTagsTableFilterComposer,
          $$MemeTagsTableOrderingComposer,
          $$MemeTagsTableAnnotationComposer,
          $$MemeTagsTableCreateCompanionBuilder,
          $$MemeTagsTableUpdateCompanionBuilder,
          (MemeTag, $$MemeTagsTableReferences),
          MemeTag,
          PrefetchHooks Function({bool memeId, bool tagId})
        > {
  $$MemeTagsTableTableManager(_$AppDatabase db, $MemeTagsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MemeTagsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MemeTagsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MemeTagsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> memeId = const Value.absent(),
            Value<int> tagId = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => MemeTagsCompanion(memeId: memeId, tagId: tagId, rowid: rowid),
          createCompanionCallback:
              ({
                required int memeId,
                required int tagId,
                Value<int> rowid = const Value.absent(),
              }) => MemeTagsCompanion.insert(
                memeId: memeId,
                tagId: tagId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MemeTagsTable, MemeTag>(table),
                  $$MemeTagsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({memeId = false, tagId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (memeId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.memeId,
                        referencedTable: $$MemeTagsTableReferences._memeIdTable(
                          db,
                        ),
                        referencedColumn: $$MemeTagsTableReferences
                            ._memeIdTable(db)
                            .id,
                      ) as T;
                    }
                    if (tagId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.tagId,
                        referencedTable: $$MemeTagsTableReferences._tagIdTable(
                          db,
                        ),
                        referencedColumn: $$MemeTagsTableReferences
                            ._tagIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$MemeTagsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $MemeTagsTable,
      MemeTag,
      $$MemeTagsTableFilterComposer,
      $$MemeTagsTableOrderingComposer,
      $$MemeTagsTableAnnotationComposer,
      $$MemeTagsTableCreateCompanionBuilder,
      $$MemeTagsTableUpdateCompanionBuilder,
      (MemeTag, $$MemeTagsTableReferences),
      MemeTag,
      PrefetchHooks Function({bool memeId, bool tagId})
    >;
typedef $$AppMetaEntriesTableCreateCompanionBuilder =
    AppMetaEntriesCompanion Function({
      required String key,
      required String value,
      Value<int> rowid,
    });
typedef $$AppMetaEntriesTableUpdateCompanionBuilder =
    AppMetaEntriesCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<int> rowid,
    });

class $$AppMetaEntriesTableFilterComposer
    extends Composer<_$AppDatabase, $AppMetaEntriesTable> {
  $$AppMetaEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AppMetaEntriesTableOrderingComposer
    extends Composer<_$AppDatabase, $AppMetaEntriesTable> {
  $$AppMetaEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AppMetaEntriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $AppMetaEntriesTable> {
  $$AppMetaEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$AppMetaEntriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AppMetaEntriesTable,
          AppMetaEntry,
          $$AppMetaEntriesTableFilterComposer,
          $$AppMetaEntriesTableOrderingComposer,
          $$AppMetaEntriesTableAnnotationComposer,
          $$AppMetaEntriesTableCreateCompanionBuilder,
          $$AppMetaEntriesTableUpdateCompanionBuilder,
          (
            AppMetaEntry,
            BaseReferences<_$AppDatabase, $AppMetaEntriesTable, AppMetaEntry>,
          ),
          AppMetaEntry,
          PrefetchHooks Function()
        > {
  $$AppMetaEntriesTableTableManager(
    _$AppDatabase db,
    $AppMetaEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AppMetaEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AppMetaEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AppMetaEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> key = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => AppMetaEntriesCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => AppMetaEntriesCompanion.insert(
                key: key,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AppMetaEntriesTable, AppMetaEntry>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $AppMetaEntriesTable,
                    AppMetaEntry
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AppMetaEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AppMetaEntriesTable,
      AppMetaEntry,
      $$AppMetaEntriesTableFilterComposer,
      $$AppMetaEntriesTableOrderingComposer,
      $$AppMetaEntriesTableAnnotationComposer,
      $$AppMetaEntriesTableCreateCompanionBuilder,
      $$AppMetaEntriesTableUpdateCompanionBuilder,
      (
        AppMetaEntry,
        BaseReferences<_$AppDatabase, $AppMetaEntriesTable, AppMetaEntry>,
      ),
      AppMetaEntry,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$MemesTableTableManager get memes =>
      $$MemesTableTableManager(_db, _db.memes);
  $$TagsTableTableManager get tags => $$TagsTableTableManager(_db, _db.tags);
  $$MemeTagsTableTableManager get memeTags =>
      $$MemeTagsTableTableManager(_db, _db.memeTags);
  $$AppMetaEntriesTableTableManager get appMetaEntries =>
      $$AppMetaEntriesTableTableManager(_db, _db.appMetaEntries);
}
