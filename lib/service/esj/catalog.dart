import 'package:anx_reader/service/esj/client.dart';
import 'package:html/dom.dart';
import 'package:html/parser.dart' as html;

enum EsjCatalogIssue {
  network,
  timeout,
  certificate,
  blocked,
  challenge,
  restricted,
  signIn,
  missing,
  changed
}

class EsjCatalogFailure implements Exception {
  const EsjCatalogFailure(this.issue);
  final EsjCatalogIssue issue;
}

class EsjBook {
  const EsjBook(this.id, this.title, {this.author, this.cover});

  final String id, title;
  final String? author;
  final Uri? cover;

  Uri get url => Uri.https(EsjClient.host, '/detail/$id.html');
}

typedef EsjCatalogLink = ({String title, Uri url});

class EsjListing {
  const EsjListing(this.books, {this.tags = const [], this.next});

  final List<EsjBook> books;
  final List<EsjCatalogLink> tags;
  final Uri? next;
}

sealed class EsjContentsItem {
  const EsjContentsItem(this.title);
  final String title;
}

class EsjVolume extends EsjContentsItem {
  const EsjVolume(super.title, this.items);
  final List<EsjContentsItem> items;
}

class EsjContentsNote extends EsjContentsItem {
  const EsjContentsNote(super.title);
}

class EsjChapter extends EsjContentsItem {
  const EsjChapter(super.title, this.url,
      {this.external = false, this.extra = false});
  final Uri url;
  final bool external, extra;
}

class EsjBookDetail {
  const EsjBookDetail(
    this.book, {
    this.synopsis,
    this.category,
    this.updated,
    this.status,
    this.tags = const [],
    this.contents = const [],
  });

  final EsjBook book;
  final String? synopsis, category, updated, status;
  final List<EsjCatalogLink> tags;
  final List<EsjContentsItem> contents;
}

abstract final class EsjCatalog {
  static final originals = Uri.https(EsjClient.host, '/list-21/');
  static final _bookPath = RegExp(r'^/detail/(\d+)\.html$');
  static final _chapterPath = RegExp(r'^/forum/(\d+)/(\d+)\.html$');
  static final _listPrefix = RegExp(r'^list-\d{1,3}$');
  static final _tagPrefix = RegExp(r'^tags(?:-\d{1,3})?$');
  static final _pageFile = RegExp(r'^[1-9]\d*\.html$');
  static final _whitespace = RegExp(r'[\s\u200b]+');
  static final _extras = RegExp(
      r'^(?:[【\[（(]\s*)?(?:番外|附[录錄]|外傳|外传|補充|补充|人物[设設]定|插[画畫图圖]|公告|後記|后记)');

  // HTTPS hosts observed on the public catalog and detail pages. Covers are
  // anonymous. Redirects are validated against the same exact hosts.
  static const _coverHosts = {
    EsjClient.host,
    'i.meee.com.tw',
    'p.sda1.dev',
    'duk.tw',
    'i.ibb.co',
    'i.postimg.cc',
    's1.imagehub.cc',
    'truth.bahamut.com.tw',
    'wall.bahamut.com.tw',
    'i.imgs.ovh',
    'img.ketiv.net',
    'files.catbox.moe',
    'imgur.la',
    'i.imgur.com',
    'cdn.jsdelivr.net',
    'rotten-crimson-yidg2h0o.edgeone.dev',
    'i.loli.net',
    'r2.uploads.tw',
    'telegra.ph',
    's3.bmp.ovh',
    'e791b084.cloudflare-imgbed-9rm.pages.dev',
    'iili.io',
    'img1.mitemin.net',
    'gd-hbimg.huaban.com',
    'hi.imhi.me',
  };

  static String? bookId(Uri? uri) =>
      EsjClient.trusts(uri) ? _bookPath.firstMatch(uri!.path)?.group(1) : null;

  static bool isChapter(Uri? uri, String book) =>
      EsjClient.trusts(uri) &&
      _chapterPath.firstMatch(uri!.path)?.group(1) == book;

  static Uri search(String value) => Uri(
      scheme: 'https', host: EsjClient.host, pathSegments: ['tags', value, '']);

  static bool _safeSegment(String value) =>
      value.isNotEmpty &&
      value != '.' &&
      value != '..' &&
      !RegExp(r'[/\\\x00-\x1f]').hasMatch(value);

  static bool isListing(Uri? uri) {
    if (!EsjClient.trusts(uri) || uri!.hasQuery) return false;
    final parts = uri.pathSegments.where((part) => part.isNotEmpty).toList();
    if (parts.isEmpty) return false;
    if (_listPrefix.hasMatch(parts.first)) {
      return parts.length == 1 ||
          (parts.length == 2 && _pageFile.hasMatch(parts.last));
    }
    if (!_tagPrefix.hasMatch(parts.first) ||
        parts.length < 2 ||
        !_safeSegment(parts[1])) {
      return false;
    }
    return parts.length == 2 ||
        (parts.length == 3 && _pageFile.hasMatch(parts.last));
  }

  static String? keyword(Uri uri) =>
      isListing(uri) && _tagPrefix.hasMatch(uri.pathSegments.first)
          ? uri.pathSegments[1]
          : null;

  static int _pageNumber(Uri uri) {
    final last = uri.pathSegments.last;
    return _pageFile.hasMatch(last)
        ? int.tryParse(last.split('.').first) ?? -1
        : 1;
  }

  static bool matchesPage(Uri expected, Uri actual) {
    final id = bookId(expected);
    return id != null
        ? bookId(actual) == id && !actual.hasQuery
        : _sameListing(expected, actual) &&
            _pageNumber(expected) == _pageNumber(actual);
  }

  static bool _sameListing(Uri source, Uri? target) {
    if (!isListing(source) || !isListing(target)) return false;
    final sourcePrefix = source.pathSegments.first;
    final targetPrefix = target!.pathSegments.first;
    final term = keyword(source);
    return term != null
        ? keyword(target) == term &&
            (sourcePrefix == 'tags' || targetPrefix == sourcePrefix)
        : targetPrefix == sourcePrefix;
  }

  static bool _followingPage(Uri source, Uri? target) =>
      _sameListing(source, target) &&
      _pageNumber(target!) == _pageNumber(source) + 1;

  static bool isCover(Uri? uri) =>
      uri != null &&
      uri.scheme == 'https' &&
      uri.port == 443 &&
      uri.userInfo.isEmpty &&
      _coverHosts.contains(uri.host) &&
      uri.path.isNotEmpty &&
      (uri.host != EsjClient.host || uri.path.startsWith('/assets/'));

  static Uri? coverAddress(Uri source, String? raw) {
    final uri = _resolve(source, raw);
    if (uri == null || !isCover(uri)) return null;
    if (uri.host == EsjClient.host) {
      final path = uri.path.toLowerCase();
      if (path == '/assets/img/empty.jpg' ||
          path.startsWith('/assets/img/nophoto')) {
        return null;
      }
    }
    return uri.removeFragment();
  }

  static Uri? _coverFrom(Uri url, Iterable<Element> nodes) {
    for (final node in nodes) {
      for (final key in ['data-src', 'src']) {
        final cover = coverAddress(url, node.attributes[key]);
        if (cover != null) return cover;
      }
    }
    return null;
  }

  static Uri? _resolve(Uri source, String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      return source.resolve(raw.trim());
    } on FormatException {
      return null;
    }
  }

  static String? _text(String? raw) {
    final text = raw?.replaceAll(_whitespace, ' ').trim();
    return text == null || text.isEmpty ? null : text;
  }

  static void _checkPage(Document doc, Uri url) {
    if (!EsjClient.trusts(url)) {
      throw const EsjCatalogFailure(EsjCatalogIssue.blocked);
    }
    if (doc.querySelector(
            '#challenge-form, script[src^="/cdn-cgi/challenge-platform/"]') !=
        null) {
      throw const EsjCatalogFailure(EsjCatalogIssue.challenge);
    }
    if (url.path == EsjClient.loginPath ||
        doc.querySelector('form.login-box') != null) {
      throw const EsjCatalogFailure(EsjCatalogIssue.signIn);
    }
    // Some protected ESJ routes respond with a same-origin script redirect.
    if (doc.querySelector('#chapterList, .card-title') == null &&
        doc.querySelectorAll('script:not([src])').any((s) => RegExp(
                r'''(?:window\.)?location(?:\.href)?\s*=\s*['"]/my/login['"]''')
            .hasMatch(s.text))) {
      throw const EsjCatalogFailure(EsjCatalogIssue.signIn);
    }
  }

  static List<EsjCatalogLink> _tagLinks(Uri url, Iterable<Element> elements) {
    final links = <EsjCatalogLink>[];
    final seen = <Uri>{};
    for (final element in elements) {
      final target = _resolve(url, element.attributes['href']);
      final text = _text(element.text);
      if (text != null &&
          isListing(target) &&
          target!.pathSegments.first == 'tags' &&
          seen.add(target)) {
        links.add((title: text, url: target));
      }
    }
    return links;
  }

  static EsjListing parseListing(Uri url, String body) {
    final document = html.parse(body);
    _checkPage(document, url);
    if (!isListing(url)) {
      throw const EsjCatalogFailure(EsjCatalogIssue.changed);
    }
    final term = keyword(url);
    final heading = _text(document.querySelector('h1')?.text) ?? '';
    if (term != null &&
        heading != _text('搜尋結果：$term') &&
        heading != _text('搜尋結果: $term')) {
      throw const EsjCatalogFailure(EsjCatalogIssue.changed);
    }
    final cards = document.querySelectorAll('.card .card-title a');
    if (cards.isEmpty) {
      final empty = document.querySelectorAll('script:not([src])').any(
          (script) =>
              RegExp(r"""#page-selection['"]\)\.bootpag\(\{\s*total:\s*0\s*,""")
                  .hasMatch(script.text));
      if (term != null && empty) {
        return const EsjListing([]);
      }
      throw const EsjCatalogFailure(EsjCatalogIssue.changed);
    }

    final result = <EsjBook>[];
    final seen = <String>{};
    for (final card in document.querySelectorAll('.card')) {
      final anchor = card.querySelector('.card-title a');
      if (anchor == null) continue;
      final id = bookId(_resolve(url, anchor.attributes['href']));
      final title = _text(anchor.text);
      if (id == null || title == null || !seen.add(id)) continue;
      result.add(EsjBook(
        id,
        title,
        author: _text(card.querySelector('.card-author')?.text),
        cover: _coverFrom(
          url,
          card.querySelectorAll('.main-img [data-src], .main-img img'),
        ),
      ));
    }
    if (result.isEmpty) throw const EsjCatalogFailure(EsjCatalogIssue.changed);

    final tags = <EsjCatalogLink>[];
    for (final heading in document.querySelectorAll('.widget-title')) {
      if (heading.text.trim() == '熱門搜尋') {
        tags.addAll(
            _tagLinks(url, heading.parent?.querySelectorAll('a.tag') ?? []));
        break;
      }
    }
    return EsjListing(result, tags: tags, next: _next(document, url));
  }

  static Uri? _next(Document doc, Uri url) {
    final link = _resolve(
        url,
        doc
            .querySelector(
              '#page-selection .next:not(.disabled) a, a[rel=next]',
            )
            ?.attributes['href']);
    if (_followingPage(url, link)) return link;
    if (doc.querySelector('#page-selection') == null) return null;

    // ESJ emits the public paginator configuration before it renders the
    // visible numbered links. Only use the template from that configuration.
    final pagination =
        RegExp(r'''#page-selection['"]\)\.bootpag\(\{([\s\S]*?)\}\s*\);''');
    final fields = RegExp(r'''total:\s*(\d+)\s*,\s*page:\s*(\d+)''');
    final pattern = RegExp(r'''href:\s*['"]([^'"]*\{\{number\}\}[^'"]*)['"]''');
    for (final script in doc.querySelectorAll('script:not([src])')) {
      final config = pagination.firstMatch(script.text)?.group(1);
      if (config == null) continue;
      final numbers = fields.firstMatch(config);
      final template = pattern.firstMatch(config)?.group(1);
      if (numbers == null || template == null) continue;
      final page = int.tryParse(numbers.group(2)!);
      final total = int.tryParse(numbers.group(1)!);
      if (page == null || total == null || page < 1 || page >= total) {
        return null;
      }
      final next =
          _resolve(url, template.replaceAll('{{number}}', '${page + 1}'));
      if (_followingPage(url, next)) return next;
    }
    return null;
  }

  static EsjBookDetail parseDetail(Uri url, EsjBook book, String body) {
    final document = html.parse(body);
    _checkPage(document, url);
    final title = _text(document.querySelector('.book-detail h2')?.text);
    if (bookId(url) != book.id || title == null) {
      throw const EsjCatalogFailure(EsjCatalogIssue.changed);
    }

    final fields = <String, String>{};
    for (final row in document.querySelectorAll('ul.book-detail > li')) {
      final text = _text(row.text);
      final split = text == null ? -1 : text.indexOf(RegExp('[:：]'));
      if (text != null && split > 0) {
        final value = _text(text.substring(split + 1));
        if (value != null) fields[text.substring(0, split).trim()] = value;
      }
    }
    final desc = document.querySelector('#details .description');
    for (final hidden
        in desc?.querySelectorAll('script, style, iframe') ?? <Element>[]) {
      hidden.remove();
    }
    final paragraphs = desc?.querySelectorAll('p');
    final synopsis = paragraphs == null || paragraphs.isEmpty
        ? _text(desc?.text)
        : paragraphs.map((p) => _text(p.text)).whereType<String>().join('\n\n');
    final cover = _coverFrom(
      url,
      document.querySelectorAll(
          '.product-gallery [data-src], .product-gallery img'),
    );
    final tags = _tagLinks(
        url,
        document.querySelectorAll(
          '.offcanvas-wrapper section.widget-tags a.tag[href^="/tags/"]',
        ));
    final directory = document.querySelector('#chapterList');
    return EsjBookDetail(
      EsjBook(
        book.id,
        title,
        author: fields['作者'] ?? book.author,
        cover: cover ?? book.cover,
      ),
      synopsis: synopsis,
      category: fields['類型'] ?? fields['类型'],
      updated: fields['更新日期'] ?? fields['更新時間'] ?? fields['更新时间'],
      status: fields['狀態'] ?? fields['状态'],
      tags: tags,
      contents:
          directory == null ? [] : _contents(directory, url, book.id, <Uri>{}),
    );
  }

  static List<EsjContentsItem> _contents(
    Element root,
    Uri source,
    String book,
    Set<Uri> seen,
  ) {
    final items = <EsjContentsItem>[];
    for (final node in root.children) {
      switch (node.localName) {
        case 'details':
          final title = _text(node.children
              .where((e) => e.localName == 'summary')
              .firstOrNull
              ?.text);
          final children = _contents(node, source, book, seen);
          if (title != null && children.isNotEmpty) {
            items.add(EsjVolume(title, children));
          } else {
            items.addAll(children);
          }
        case 'summary' || 'script' || 'style' || 'iframe':
          break;
        case 'p' when node.classes.contains('non'):
          final note = _text(node.text);
          if (note != null) items.add(EsjContentsNote(note));
        case 'a':
          final target = _resolve(source, node.attributes['href']);
          final title =
              _text(node.text) ?? _text(node.attributes['data-title']);
          if (title == null || target == null) break;
          if (isChapter(target, book)) {
            final canonical = Uri.https(EsjClient.host, target.path);
            if (seen.add(canonical)) {
              items.add(
                  EsjChapter(title, canonical, extra: _extras.hasMatch(title)));
            }
          } else if (!EsjClient.trusts(target) &&
              target.scheme == 'https' &&
              target.hasAuthority &&
              target.userInfo.isEmpty &&
              target.port == 443 &&
              node.attributes.containsKey('data-title') &&
              target.host != 'esjzone.one' &&
              target.host != 'esjzone.cc' &&
              target.host != 'www.esjzone.cc' &&
              seen.add(target)) {
            items.add(EsjChapter(title, target, external: true));
          }
        default:
          items.addAll(_contents(node, source, book, seen));
      }
    }
    return items;
  }
}
