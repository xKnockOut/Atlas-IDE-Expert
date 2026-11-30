unit Core.DocServe.Pages;

// Host-Rolle Core: HTML-Seiten des Doku-Servers (--doc-serve, #2429) aus dem JSON des Doku-Modells
// (Atlas.Common.DocBrowser.Model). Rahmen mit Suchfeld und Units links, Übersicht, Seiten zu Unit, Typ und Mitglied,
// Suche. Helles und dunkles Farbschema nach dem System; kein JavaScript. Adressen: /doc/<Unit>[/<Typ>[/<Mitglied>]].

interface

uses
  System.JSON;

type
  TDocServePages = class
  public
    /// <summary>Text für HTML maskiert (&lt; &gt; &amp; &quot;).</summary>
    class function Escape(const AText: string): string; static;
    /// <summary>Adresse zu APath ("TTyp.Mitglied", '' = Unit) in AUnit; Teile %-kodiert (UTF-8).</summary>
    class function SymbolUrl(const AUnit, APath: string): string; static;
    /// <summary>Abschnitte einer Doku ({"sections":[…]}) als HTML.</summary>
    class function DocHtml(ADoc: TJSONObject): string; static;
    /// <summary>Ganze Seite: Titel ATitle, Projekt AProject, Units aus ATree links, Inhalt ABody, Suchtext AQuery.
    /// </summary>
    class function Page(const ATitle, AProject: string; ATree: TJSONObject; const ABody, AQuery: string): string;
      static;
    /// <summary>Übersicht: Abdeckung des Projekts und Tabelle der Units.</summary>
    class function IndexBody(const AProject: string; ATree: TJSONObject): string; static;
    /// <summary>Seite einer Unit: Typen und Routinen mit Kurztext.</summary>
    class function UnitBody(APage: TJSONObject): string; static;
    /// <summary>Seite eines Typs (mit "members") oder eines Mitglieds bzw. einer Routine.</summary>
    class function SymbolBody(APage: TJSONObject): string; static;
    /// <summary>Treffer der Suche AQuery.</summary>
    class function SearchBody(const AQuery: string; AResults: TJSONObject): string; static;
    /// <summary>Hinweis, dass es APath nicht gibt.</summary>
    class function NotFoundBody(const APath: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections, // Inline-Funktionen von TJSONArray (H2443)
  Atlas.Text.Json,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  TDocServePageText = (Search, Coverage, Units, Types, Routines, Members, Ancestors, Interfaces, Descendants,
    Overloads, Parameters, Returns, Value, Exceptions, Remarks, Example, SeeAlso, TypeParameters, Note,
    InheritedFrom, BelongsTo, NoResults, MoreResults, NotFound, Documented);

{$SCOPEDENUMS OFF}

const
  cTexts: array[TDocServePageText] of TAtlasText = (
    (De: 'Suchen'; En: 'Search'),
    (De: 'Doku-Abdeckung'; En: 'Documentation coverage'),
    (De: 'Units'; En: 'Units'),
    (De: 'Typen'; En: 'Types'),
    (De: 'Routinen'; En: 'Routines'),
    (De: 'Mitglieder'; En: 'Members'),
    (De: 'Vorfahren'; En: 'Ancestors'),
    (De: 'Interfaces'; En: 'Interfaces'),
    (De: 'Nachfahren'; En: 'Descendants'),
    (De: 'Überladungen'; En: 'Overloads'),
    (De: 'Parameter'; En: 'Parameters'),
    (De: 'Rückgabe'; En: 'Returns'),
    (De: 'Wert'; En: 'Value'),
    (De: 'Exceptions'; En: 'Exceptions'),
    (De: 'Hinweise'; En: 'Remarks'),
    (De: 'Beispiel'; En: 'Example'),
    (De: 'Siehe auch'; En: 'See also'),
    (De: 'Typparameter'; En: 'Type parameters'),
    (De: 'Umsetzung'; En: 'Implementation note'),
    (De: 'Doku geerbt von %s'; En: 'Documentation inherited from %s'),
    (De: 'Gehört zu'; En: 'Belongs to'),
    (De: 'Keine Treffer für „%s“.'; En: 'No results for "%s".'),
    (De: 'Weitere Treffer; Suche genauer fassen.'; En: 'More results; refine the search.'),
    (De: '„%s“ gibt es nicht (mehr).'; En: '"%s" does not exist (any more).'),
    (De: '%d von %d dokumentiert'; En: '%d of %d documented'));

  cStyle =
    ':root{--bg:#fff;--fg:#1f2328;--muted:#59636e;--line:#d1d9e0;--link:#0969da;--code:#f6f8fa}' +
    '@media (prefers-color-scheme: dark){:root{--bg:#0d1117;--fg:#e6edf3;--muted:#9198a1;--line:#3d444d;' +
    '--link:#4493f8;--code:#151b23}}' +
    'body{margin:0;background:var(--bg);color:var(--fg);font:15px/1.5 system-ui,sans-serif}' +
    'a{color:var(--link);text-decoration:none}a:hover{text-decoration:underline}' +
    'header{display:flex;gap:16px;align-items:center;padding:8px 16px;border-bottom:1px solid var(--line)}' +
    'header form{margin-left:auto}input{font:inherit;padding:4px 8px;background:var(--bg);color:var(--fg);' +
    'border:1px solid var(--line);border-radius:6px}' +
    '.wrap{display:flex;min-height:calc(100vh - 50px)}' +
    'nav{width:260px;flex:none;overflow:auto;padding:8px 16px;border-right:1px solid var(--line);font-size:14px}' +
    'nav ul{list-style:none;margin:0;padding:0}main{flex:1;min-width:0;padding:8px 24px}' +
    '.pct,.muted,.loc{color:var(--muted);font-size:13px}code,pre{background:var(--code);border-radius:4px;' +
    'font:13px ui-monospace,monospace}code{padding:1px 4px}pre{padding:8px;overflow:auto}' +
    'table{border-collapse:collapse}td,th{padding:2px 12px 2px 0;text-align:left;vertical-align:top}' +
    '@media (max-width:700px){.wrap{display:block}nav{width:auto;border-right:0}}';

  cRunKinds: array[0..10] of string = ('text', 'code', 'ref', 'link', 'paramref', 'keyword', 'br', 'para',
    'codeblock', 'bullet', 'cell');

class function TDocServePages.Escape(const AText: string): string;
begin
  Result := AText.Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;').Replace('"', '&quot;');
end;

function Encode(const AText: string): string;
var
  mByte: Byte;
begin
  Result := '';
  for mByte in TEncoding.UTF8.GetBytes(AText) do
  begin
    if CharInSet(Char(mByte), ['A'..'Z', 'a'..'z', '0'..'9', '-', '.', '_', '~']) then
    begin
      Result := Result + Char(mByte);
    end
    else
    begin
      Result := Result + '%' + IntToHex(mByte, 2);
    end;
  end;
end;

class function TDocServePages.SymbolUrl(const AUnit, APath: string): string;
var
  mPart: string;
begin
  Result := '/doc/' + Encode(AUnit);
  if APath = '' then
  begin
    Exit;
  end;
  for mPart in APath.Split(['.']) do
  begin
    Result := Result + '/' + Encode(mPart);
  end;
end;

function Link(const AHref, AText: string): string;
begin
  Result := '<a href="' + TDocServePages.Escape(AHref) + '">' + TDocServePages.Escape(AText) + '</a>';
end;

function PercentText(AObject: TJSONObject): string;
begin
  Result := FormatFloat('0.#', TJsonRead.Float(AObject, 'percent'), TFormatSettings.Invariant) + ' %';
end;

/// <summary>Ziel eines Verweises: Seite in seiner Unit (Pfad ohne vorangestellten Unitnamen), sonst die Suche.
/// </summary>
function RefHref(ARun: TJSONObject): string;
var
  mUnit, mPath: string;
begin
  mUnit := TJsonRead.Text(ARun, 'unit');
  mPath := TJsonRead.Text(ARun, 'target');
  if mPath = '' then
  begin
    mPath := TJsonRead.Text(ARun, 'name');
  end;
  if mUnit = '' then
  begin
    Exit('/search?q=' + Encode(mPath));
  end;
  if mPath.StartsWith(mUnit + '.', True) then
  begin
    mPath := Copy(mPath, Length(mUnit) + 2, MaxInt);
  end;
  Result := TDocServePages.SymbolUrl(mUnit, mPath);
end;

function StyledText(ARun: TJSONObject): string;
begin
  Result := TDocServePages.Escape(TJsonRead.Text(ARun, 'text'));
  if TJsonRead.Flag(ARun, 'bold') then
  begin
    Result := '<b>' + Result + '</b>';
  end;
  if TJsonRead.Flag(ARun, 'italic') then
  begin
    Result := '<i>' + Result + '</i>';
  end;
end;

function RunHtml(ARun: TJSONObject): string;
var
  mText: string;
begin
  mText := TJsonRead.Text(ARun, 'text');
  case IndexStr(TJsonRead.Text(ARun, 'kind'), cRunKinds) of
    1, 4, 5:
      Result := '<code>' + TDocServePages.Escape(mText) + '</code>';
    2:
      begin
        if mText = '' then
        begin
          mText := TJsonRead.Text(ARun, 'target');
        end;
        Result := Link(RefHref(ARun), mText);
      end;
    3:
      Result := Link(TJsonRead.Text(ARun, 'target'), mText);
    6:
      Result := '<br>';
    7:
      Result := '<br><br>';
    8:
      Result := '<pre>' + TDocServePages.Escape(mText) + '</pre>';
    9:
      Result := '<br>' + StringOfChar(Char(' '), 2 * TJsonRead.IntOr(ARun, 'level', 0)) + '• ' + StyledText(ARun);
    10:
      Result := ' | ' + StyledText(ARun);
  else
    Result := StyledText(ARun);
  end;
end;

function RunsHtml(ASection: TJSONObject): string;
var
  mRun: TJSONObject;
begin
  Result := '';
  for mRun in TJsonRead.Objects(ASection, 'runs') do
  begin
    Result := Result + RunHtml(mRun);
  end;
end;

/// <summary>Überschrift eines Abschnitts; '' für summary.</summary>
function SectionTitle(const AKind: string): string;
const
  cKinds: array[0..9] of string = ('summary', 'param', 'typeparam', 'returns', 'value', 'exception', 'remarks',
    'example', 'seealso', 'implementationNote');
  cTitles: array[1..9] of TDocServePageText = (TDocServePageText.Parameters,
    TDocServePageText.TypeParameters, TDocServePageText.Returns, TDocServePageText.Value,
    TDocServePageText.Exceptions, TDocServePageText.Remarks, TDocServePageText.Example, TDocServePageText.SeeAlso,
    TDocServePageText.Note);
var
  mIndex: Integer;
begin
  mIndex := IndexStr(AKind, cKinds);
  if mIndex < 1 then
  begin
    Exit('');
  end;
  Result := cTexts[cTitles[mIndex]].Text;
end;

/// <summary>Benannter Eintrag (Parameter, Exception) als dt/dd; Exception mit Fundort als Verweis.</summary>
function NamedEntry(ASection: TJSONObject): string;
var
  mName: string;
  mRef: TJSONObject;
begin
  mName := '<code>' + TDocServePages.Escape(TJsonRead.Text(ASection, 'name')) + '</code>';
  mRef := TJsonRead.Obj(ASection, 'ref');
  if (mRef <> nil) and (TJsonRead.Text(mRef, 'unit') <> '') then
  begin
    mName := Link(RefHref(mRef), TJsonRead.Text(ASection, 'name'));
  end;
  Result := '<dt>' + mName + '</dt><dd>' + RunsHtml(ASection) + '</dd>';
end;

class function TDocServePages.DocHtml(ADoc: TJSONObject): string;
var
  mSection: TJSONObject;
  mKind, mOpenList: string;
begin
  Result := '';
  mOpenList := '';
  for mSection in TJsonRead.Objects(ADoc, 'sections') do
  begin
    mKind := TJsonRead.Text(mSection, 'kind');
    if (mOpenList <> '') and (mKind <> mOpenList) then
    begin
      Result := Result + '</dl>';
      mOpenList := '';
    end;
    if mKind = 'summary' then
    begin
      Result := Result + '<p class="summary">' + RunsHtml(mSection) + '</p>';
    end
    else if TJsonRead.Text(mSection, 'name') <> '' then
    begin
      if mOpenList = '' then
      begin
        Result := Result + '<h3>' + Escape(SectionTitle(mKind)) + '</h3><dl>';
        mOpenList := mKind;
      end;
      Result := Result + NamedEntry(mSection);
    end
    else
    begin
      Result := Result + '<h3>' + Escape(SectionTitle(mKind)) + '</h3><div>' + RunsHtml(mSection) + '</div>';
    end;
  end;
  if mOpenList <> '' then
  begin
    Result := Result + '</dl>';
  end;
end;

function UnitList(ATree: TJSONObject): string;
var
  mUnit: TJSONObject;
begin
  Result := '<ul>';
  if ATree <> nil then
  begin
    for mUnit in TJsonRead.Objects(ATree, 'units') do
    begin
      Result := Result + '<li>' + Link(TDocServePages.SymbolUrl(TJsonRead.Text(mUnit, 'name'), ''),
        TJsonRead.Text(mUnit, 'name')) + ' <span class="pct">' + PercentText(mUnit) + '</span></li>';
    end;
  end;
  Result := Result + '</ul>';
end;

class function TDocServePages.Page(const ATitle, AProject: string; ATree: TJSONObject;
  const ABody, AQuery: string): string;
begin
  Result := '<!DOCTYPE html><html><head><meta charset="utf-8">' +
    '<meta name="viewport" content="width=device-width, initial-scale=1">' +
    '<title>' + Escape(ATitle + ' – ' + AProject) + '</title><style>' + cStyle + '</style></head><body>' +
    '<header><a href="/"><b>' + Escape(AProject) + '</b></a>' +
    '<form action="/search" method="get"><input type="search" name="q" value="' + Escape(AQuery) +
    '" placeholder="' + Escape(cTexts[TDocServePageText.Search].Text) + '"></form></header>' +
    '<div class="wrap"><nav>' + UnitList(ATree) + '</nav><main>' + ABody + '</main></div></body></html>';
end;

class function TDocServePages.IndexBody(const AProject: string; ATree: TJSONObject): string;
var
  mUnit: TJSONObject;
begin
  Result := '<h1>' + Escape(AProject) + '</h1><p>' + Escape(cTexts[TDocServePageText.Coverage].Text) + ': <b>' +
    PercentText(ATree) + '</b> <span class="muted">' + Escape(cTexts[TDocServePageText.Documented].Fmt(
    [TJsonRead.Int(ATree, 'documented'), TJsonRead.Int(ATree, 'total')])) + '</span></p>' +
    '<h2>' + Escape(cTexts[TDocServePageText.Units].Text) + '</h2><table>';
  for mUnit in TJsonRead.Objects(ATree, 'units') do
  begin
    Result := Result + '<tr><td>' + Link(SymbolUrl(TJsonRead.Text(mUnit, 'name'), ''), TJsonRead.Text(mUnit, 'name')) +
      '</td><td class="pct">' + PercentText(mUnit) + '</td><td class="loc">' + Escape(TJsonRead.Text(mUnit, 'file')) +
      '</td></tr>';
  end;
  Result := Result + '</table>';
end;

/// <summary>Tabelle der Einträge AItems mit Art, Verweis (Pfad APrefix + Name) und Kurztext.</summary>
function ItemTable(const ATitle: string; const AItems: TArray<TJSONObject>; const AUnit, APrefix: string): string;
var
  mItem: TJSONObject;
begin
  if Length(AItems) = 0 then
  begin
    Exit('');
  end;
  Result := '<h2>' + TDocServePages.Escape(ATitle) + '</h2><table>';
  for mItem in AItems do
  begin
    Result := Result + '<tr><td class="muted">' + TDocServePages.Escape(TJsonRead.Text(mItem, 'kind')) +
      '</td><td>' + Link(TDocServePages.SymbolUrl(AUnit, APrefix + TJsonRead.Text(mItem, 'name')),
      TJsonRead.Text(mItem, 'name')) + '</td><td>' + TDocServePages.Escape(TJsonRead.Text(mItem, 'summary')) +
      '</td></tr>';
  end;
  Result := Result + '</table>';
end;

function Location(APage: TJSONObject): string;
begin
  Result := '<p class="loc">' + TDocServePages.Escape(TJsonRead.Text(APage, 'file') + ':' +
    IntToStr(TJsonRead.IntOr(APage, 'line', 0))) + '</p>';
end;

class function TDocServePages.UnitBody(APage: TJSONObject): string;
var
  mUnit: string;
begin
  mUnit := TJsonRead.Text(APage, 'name');
  Result := '<h1>unit ' + Escape(mUnit) + '</h1><p class="loc">' + Escape(TJsonRead.Text(APage, 'file')) + '</p>' +
    ItemTable(cTexts[TDocServePageText.Types].Text, TJsonRead.Objects(APage, 'types'), mUnit, '') +
    ItemTable(cTexts[TDocServePageText.Routines].Text, TJsonRead.Objects(APage, 'routines'), mUnit, '');
end;

/// <summary>Verweise auf die Fundorte in AItems ("name", "unit"), durch ASeparator getrennt.</summary>
function Locations(const ATitle: string; const AItems: TArray<TJSONObject>; const ASeparator: string): string;
var
  mItem: TJSONObject;
  mLinks: TArray<string>;
begin
  if Length(AItems) = 0 then
  begin
    Exit('');
  end;
  mLinks := nil;
  for mItem in AItems do
  begin
    mLinks := mLinks + [Link(RefHref(mItem), TJsonRead.Text(mItem, 'name'))];
  end;
  Result := '<h2>' + TDocServePages.Escape(ATitle) + '</h2><p>' + string.Join(ASeparator, mLinks) + '</p>';
end;

/// <summary>Kopf aller Symbolseiten: Art und Name, Fundort, Signatur, Herkunft geerbter Doku, Doku.</summary>
function SymbolHead(APage: TJSONObject): string;
var
  mFrom: string;
begin
  Result := '<h1>' + TDocServePages.Escape(TJsonRead.Text(APage, 'kind') + ' ' + TJsonRead.Text(APage, 'name')) +
    '</h1>' + Location(APage);
  if TJsonRead.Text(APage, 'signature') <> '' then
  begin
    Result := Result + '<pre class="sig">' + TDocServePages.Escape(TJsonRead.Text(APage, 'signature')) + '</pre>';
  end;
  mFrom := TJsonRead.Text(APage, 'inheritedFrom');
  if mFrom <> '' then
  begin
    Result := Result + '<p class="muted">' + TDocServePages.Escape(
      cTexts[TDocServePageText.InheritedFrom].Fmt([mFrom])) + '</p>';
  end;
  Result := Result + TDocServePages.DocHtml(TJsonRead.Obj(APage, 'doc'));
end;

function TypeBody(APage: TJSONObject): string;
var
  mUnit, mName: string;
begin
  mUnit := TJsonRead.Text(APage, 'unit');
  mName := TJsonRead.Text(APage, 'name');
  Result := SymbolHead(APage) +
    Locations(cTexts[TDocServePageText.Ancestors].Text, TJsonRead.Objects(APage, 'ancestors'), ' → ') +
    Locations(cTexts[TDocServePageText.Interfaces].Text, TJsonRead.Objects(APage, 'interfaces'), ', ') +
    Locations(cTexts[TDocServePageText.Descendants].Text, TJsonRead.Objects(APage, 'descendants'), ', ') +
    ItemTable(cTexts[TDocServePageText.Members].Text, TJsonRead.Objects(APage, 'members'), mUnit, mName + '.');
end;

function MemberBody(APage: TJSONObject): string;
var
  mUnit, mContainer: string;
  mOverload: TJSONObject;
begin
  mUnit := TJsonRead.Text(APage, 'unit');
  mContainer := TJsonRead.Text(APage, 'container');
  Result := SymbolHead(APage);
  if mContainer <> '' then
  begin
    Result := Result + '<p>' + TDocServePages.Escape(cTexts[TDocServePageText.BelongsTo].Text) + ': ' +
      Link(TDocServePages.SymbolUrl(mUnit, mContainer), mContainer) + '</p>';
  end;
  if Length(TJsonRead.Objects(APage, 'overloads')) = 0 then
  begin
    Exit;
  end;
  Result := Result + '<h2>' + TDocServePages.Escape(cTexts[TDocServePageText.Overloads].Text) + '</h2>';
  for mOverload in TJsonRead.Objects(APage, 'overloads') do
  begin
    Result := Result + '<pre class="sig">' + TDocServePages.Escape(TJsonRead.Text(mOverload, 'signature')) +
      '</pre>' + TDocServePages.DocHtml(TJsonRead.Obj(mOverload, 'doc'));
  end;
end;

class function TDocServePages.SymbolBody(APage: TJSONObject): string;
begin
  if TJsonRead.Items(APage, 'members') <> nil then
  begin
    Result := TypeBody(APage);
  end
  else
  begin
    Result := MemberBody(APage);
  end;
end;

class function TDocServePages.SearchBody(const AQuery: string; AResults: TJSONObject): string;
var
  mItem: TJSONObject;
  mPath: string;
begin
  Result := '<h1>' + Escape(cTexts[TDocServePageText.Search].Text + ': ' + AQuery) + '</h1>';
  if Length(TJsonRead.Objects(AResults, 'results')) = 0 then
  begin
    Exit(Result + '<p>' + Escape(cTexts[TDocServePageText.NoResults].Fmt([AQuery])) + '</p>');
  end;
  Result := Result + '<table>';
  for mItem in TJsonRead.Objects(AResults, 'results') do
  begin
    mPath := TJsonRead.Text(mItem, 'name');
    if TJsonRead.Text(mItem, 'container') <> '' then
    begin
      mPath := TJsonRead.Text(mItem, 'container') + '.' + mPath;
    end;
    Result := Result + '<tr><td class="muted">' + Escape(TJsonRead.Text(mItem, 'kind')) + '</td><td>' +
      Link(SymbolUrl(TJsonRead.Text(mItem, 'unit'), mPath), mPath) + '</td><td class="muted">' +
      Escape(TJsonRead.Text(mItem, 'unit')) + '</td><td>' + Escape(TJsonRead.Text(mItem, 'summary')) + '</td></tr>';
  end;
  Result := Result + '</table>';
  if TJsonRead.Flag(AResults, 'more') then
  begin
    Result := Result + '<p class="more muted">' + Escape(cTexts[TDocServePageText.MoreResults].Text) + '</p>';
  end;
end;

class function TDocServePages.NotFoundBody(const APath: string): string;
begin
  Result := '<h1>404</h1><p>' + Escape(cTexts[TDocServePageText.NotFound].Fmt([APath])) + '</p>';
end;

initialization
  TAtlasTextTables.Add('Core.DocServe.Pages', cTexts);

end.
