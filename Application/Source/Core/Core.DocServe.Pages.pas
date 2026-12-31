/// <summary>HTML-Seiten des Doku-Servers (--doc-serve) aus dem JSON des Doku-Modells.</summary>
/// <remarks>
/// Host-Rolle Core: HTML-Seiten des Doku-Servers (--doc-serve, #2429) aus dem JSON des Doku-Modells
/// (Atlas.Common.DocBrowser.Model). Rahmen mit Suchfeld und Units links, Übersicht, Seiten zu Unit, Typ und Mitglied,
/// Suche. Helles und dunkles Farbschema nach dem System. Adressen: /doc/&lt;Unit&gt;[/&lt;Typ&gt;[/&lt;Mitglied&gt;]].
/// Der Baum links steht flach (nach Projekt) und nach Ordnern (#3885, TDocFolders wie im Fenster „Atlas-Doku“) in der
/// Seite; zwei Schalter über dem Baum wählen die Ordneransicht und „Nur undokumentiert“ (Vollständiges trägt die Klasse
/// "done") und merken die Wahl im localStorage. Das ist das einzige Skript; ohne Skript bleibt der Baum flach.
/// </remarks>
unit Core.DocServe.Pages;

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
    /// <summary>Ganze Seite: Titel ATitle, Projekt AProject, Baum aus ATree links (Suchfeld darüber), Inhalt ABody,
    /// Suchtext AQuery. ACurrentUnit ist die gezeigte Unit, AOpenProject das mit "p" gewünschte Projekt: Nur dessen
    /// Units stehen im Baum (bei mehreren Projekten); ohne "p" das erste Projekt mit ACurrentUnit.</summary>
    class function Page(const ATitle, AProject: string; ATree: TJSONObject; const ABody, AQuery, ACurrentUnit,
      AOpenProject: string): string; static;
    /// <summary>Übersicht: Abdeckung, bei mehreren Projekten deren Tabelle und nur die Units von AOpenProject; sonst
    /// alle Units.</summary>
    class function IndexBody(const AProject: string; ATree: TJSONObject; const AOpenProject: string): string;
      static;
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
  Atlas.Text.DocFolders,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  TDocServePageText = (Search, Coverage, Units, Types, Routines, Members, Ancestors, Interfaces, Descendants,
    Overloads, Parameters, Returns, Value, Exceptions, Remarks, Example, SeeAlso, TypeParameters, Note,
    InheritedFrom, BelongsTo, NoResults, MoreResults, NotFound, Documented, Projects, ClearSearch, ByFolder,
    OnlyUndocumented, NoFolder);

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
    (De: '%d von %d dokumentiert'; En: '%d of %d documented'),
    (De: 'Projekte'; En: 'Projects'),
    (De: 'Suche leeren'; En: 'Clear search'),
    (De: 'Nach Ordnern'; En: 'By folder'),
    (De: 'Nur undokumentiert'; En: 'Only undocumented'),
    (De: '(ohne Ordner)'; En: '(no folder)'));

  cStyle =
    ':root{--bg:#fff;--fg:#1f2328;--muted:#59636e;--line:#d1d9e0;--link:#0969da;--code:#f6f8fa}' +
    '@media (prefers-color-scheme: dark){:root{--bg:#0d1117;--fg:#e6edf3;--muted:#9198a1;--line:#3d444d;' +
    '--link:#4493f8;--code:#151b23}}' +
    'body{margin:0;background:var(--bg);color:var(--fg);font:15px/1.5 system-ui,sans-serif}' +
    'a{color:var(--link);text-decoration:none}a:hover{text-decoration:underline}' +
    'header{display:flex;gap:16px;align-items:center;padding:8px 16px;border-bottom:1px solid var(--line)}' +
    'input{font:inherit;padding:4px 8px;background:var(--bg);color:var(--fg);border:1px solid var(--line);' +
    'border-radius:6px}.find{position:relative;margin:0 0 8px}.find input{width:100%;box-sizing:border-box;' +
    'padding-right:26px}.clear{position:absolute;right:8px;top:4px;color:var(--muted)}' +
    'nav ul ul{padding-left:14px}.proj>a{font-weight:600}.cur>a{font-weight:600}' +
    '.wrap{display:flex;min-height:calc(100vh - 50px)}' +
    'nav{width:320px;flex:none;overflow:auto;padding:8px 16px;border-right:1px solid var(--line);font-size:14px;' +
    'overflow-wrap:anywhere}.pct{white-space:nowrap}' +
    'nav ul{list-style:none;margin:0;padding:0}main{flex:1;min-width:0;padding:8px 24px}' +
    '.pct,.muted,.loc{color:var(--muted);font-size:13px}code,pre{background:var(--code);border-radius:4px;' +
    'font:13px ui-monospace,monospace}code{padding:1px 4px}pre{padding:8px;overflow:auto}' +
    'table{border-collapse:collapse}td,th{padding:2px 12px 2px 0;text-align:left;vertical-align:top}' +
    '@media (max-width:700px){.wrap{display:block}nav{width:auto;border-right:0}}' +
    '.views{display:flex;flex-wrap:wrap;gap:4px 12px;margin:0 0 8px;font-size:13px;color:var(--muted)}' +
    '.folders{display:none}nav.byfolder .folders{display:block}nav.byfolder .flat{display:none}' +
    'nav.undoc .done{display:none}summary{cursor:pointer}';

  /// <summary>Schalter über dem Baum: Klasse an nav setzen und im localStorage merken.</summary>
  cScript =
    '<script>(function(){var n=document.querySelector("nav");' +
    '[["byFolder","byfolder"],["undoc","undoc"]].forEach(function(p){var b=document.getElementById(p[0]),' +
    'k="atlasDoc."+p[0];try{b.checked=localStorage.getItem(k)==="1";}catch(e){}n.classList.toggle(p[1],b.checked);' +
    'b.addEventListener("change",function(){n.classList.toggle(p[1],b.checked);' +
    'try{localStorage.setItem(k,b.checked?"1":"0");}catch(e){}});});})();</script>';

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

/// <summary>Zeichen eines Listeneintrags („•“, „1.“) mit Einzug nach der Ebene; '' bei Einträgen ohne Zeichen. Der Text
/// des Eintrags folgt in eigenen Läufen.</summary>
function BulletHtml(ARun: TJSONObject): string;
var
  mLevel: Integer;
begin
  Result := '';
  if TJsonRead.Text(ARun, 'text') = '' then
  begin
    Exit;
  end;
  for mLevel := 1 to TJsonRead.IntOr(ARun, 'level', 0) do
  begin
    Result := Result + '&nbsp;&nbsp;';
  end;
  Result := Result + StyledText(ARun) + ' ';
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
      Result := '<br>' + BulletHtml(ARun);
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

/// <summary>Anhang "?p=" für die Adresse einer Unit, die unter dem Projekt AProject im Baum steht.</summary>
function OpenQuery(const AProject: string): string;
begin
  Result := '';
  if AProject <> '' then
  begin
    Result := '?p=' + Encode(AProject);
  end;
end;

/// <summary>Klassen eines Eintrags im Baum: gezeigte Unit ("cur") und vollständig dokumentiert ("done", blendet
/// „Nur undokumentiert“ aus); '' ohne.</summary>
function ItemClass(const ABase: string; ACurrent, ADone: Boolean): string;
var
  mClasses: string;
begin
  mClasses := ABase;
  if ACurrent then
  begin
    mClasses := Trim(mClasses + ' cur');
  end;
  if ADone then
  begin
    mClasses := Trim(mClasses + ' done');
  end;
  Result := '';
  if mClasses <> '' then
  begin
    Result := ' class="' + mClasses + '"';
  end;
end;

function Complete(AObject: TJSONObject): Boolean;
begin
  Result := TJsonRead.Int(AObject, 'documented') >= TJsonRead.Int(AObject, 'total');
end;

function UnitItem(AUnit: TJSONObject; const ACurrent, AProject: string): string;
var
  mName: string;
begin
  mName := TJsonRead.Text(AUnit, 'name');
  Result := '<li' + ItemClass('', SameText(mName, ACurrent), Complete(AUnit));
  Result := Result + '>' + Link(TDocServePages.SymbolUrl(mName, '') + OpenQuery(AProject), mName) +
    ' <span class="pct">' + PercentText(AUnit) + '</span></li>';
end;

/// <summary>Name des Projekts, dessen Units der Baum zeigt: das gewünschte, sonst das erste mit der Unit ACurrent.
/// </summary>
function ProjectToOpen(const AProjects: TArray<TJSONObject>; const AWanted, ACurrent: string): string;
var
  mProject: TJSONObject;
  mName: string;
begin
  Result := '';
  for mProject in AProjects do
  begin
    if (AWanted <> '') and SameText(TJsonRead.Text(mProject, 'name'), AWanted) then
    begin
      Exit(TJsonRead.Text(mProject, 'name'));
    end;
  end;
  if ACurrent = '' then
  begin
    Exit;
  end;
  for mProject in AProjects do
  begin
    for mName in TJsonRead.Strings(mProject, 'units') do
    begin
      if SameText(mName, ACurrent) then
      begin
        Exit(TJsonRead.Text(mProject, 'name'));
      end;
    end;
  end;
end;

/// <summary>Units von AProject in der Reihenfolge des Projekts (nur bekannte).</summary>
function ProjectUnitObjects(AProject: TJSONObject; AUnits: TDictionary<string, TJSONObject>): TArray<TJSONObject>;
var
  mNames: TArray<string>;
  mUnit: TJSONObject;
  mIndex, mCount: Integer;
begin
  mNames := TJsonRead.Strings(AProject, 'units');
  Result := nil;
  SetLength(Result, Length(mNames));
  mCount := 0;
  for mIndex := 0 to High(mNames) do
  begin
    if AUnits.TryGetValue(UpperCase(mNames[mIndex]), mUnit) then
    begin
      Result[mCount] := mUnit;
      Inc(mCount);
    end;
  end;
  SetLength(Result, mCount);
end;

/// <summary>Units von AProject (in der Reihenfolge des Baums) als verschachtelte Liste.</summary>
function ProjectUnits(const AUnits: TArray<TJSONObject>; const ACurrent, AProject: string): string;
var
  mUnit: TJSONObject;
begin
  Result := '<ul>';
  for mUnit in AUnits do
  begin
    Result := Result + UnitItem(mUnit, ACurrent, AProject);
  end;
  Result := Result + '</ul>';
end;

/// <summary>Ordner oder Unit der Ordneransicht als Listeneintrag; ein Ordner öffnet details und eine Liste, die
/// FolderList schließt. AOpen: Ordner auf dem Weg zur gezeigten Unit.</summary>
function FolderItem(const ANode: TDocFolderNode; AOpen: Boolean; const ACurrent, AProject: string): string;
var
  mPercent, mName: string;
begin
  mPercent := ' <span class="pct">' + FormatFloat('0.#', ANode.Percent, TFormatSettings.Invariant) + ' %</span>';
  if ANode.IsFolder then
  begin
    mName := ANode.Name;
    if ANode.NoFolder then
    begin
      mName := cTexts[TDocServePageText.NoFolder].Text;
    end;
    Result := '<li' + ItemClass('dir', False, ANode.Complete) + '><details';
    if AOpen then
    begin
      Result := Result + ' open';
    end;
    Exit(Result + '><summary>' + TDocServePages.Escape(mName) + mPercent + '</summary><ul>');
  end;
  mName := ANode.Name;
  Result := '<li' + ItemClass('', SameText(mName, ACurrent), ANode.Complete) + '><a href="' +
    TDocServePages.Escape(TDocServePages.SymbolUrl(mName, '') + OpenQuery(AProject)) + '" title="' +
    TDocServePages.Escape(mName) + '">' + TDocServePages.Escape(ANode.ShortName) + '</a>' + mPercent + '</li>';
end;

/// <summary>Ordner auf dem Weg zur Unit ACurrent in ANodes (aufgeklappt zeigen).</summary>
function OpenFolders(const ANodes: TArray<TDocFolderNode>; const ACurrent: string): TArray<Boolean>;
var
  mIndex, mParent: Integer;
begin
  Result := nil;
  SetLength(Result, Length(ANodes));
  for mIndex := 0 to High(ANodes) do
  begin
    if ANodes[mIndex].IsFolder or not SameText(ANodes[mIndex].Name, ACurrent) then
    begin
      Continue;
    end;
    mParent := ANodes[mIndex].Parent;
    while mParent >= 0 do
    begin
      Result[mParent] := True;
      mParent := ANodes[mParent].Parent;
    end;
  end;
end;

/// <summary>Ordneransicht der Units AUnits (#3885) aus TDocFolders wie im Fenster „Atlas-Doku“: Ordner als details
/// mit summierter Abdeckung, Units gekürzt mit vollem Namen im title.</summary>
function FolderList(const AUnits: TArray<TJSONObject>; const ACurrent, AProject: string): string;
var
  mInput: TArray<TDocFolderUnit>;
  mNodes: TArray<TDocFolderNode>;
  mOpen: TArray<Boolean>;
  mHtml: TStringBuilder;
  mIndex, mDepth: Integer;
begin
  mInput := nil;
  SetLength(mInput, Length(AUnits));
  for mIndex := 0 to High(AUnits) do
  begin
    mInput[mIndex].Name := TJsonRead.Text(AUnits[mIndex], 'name');
    mInput[mIndex].FileName := TJsonRead.Text(AUnits[mIndex], 'file');
    mInput[mIndex].Total := TJsonRead.Int(AUnits[mIndex], 'total');
    mInput[mIndex].Documented := TJsonRead.Int(AUnits[mIndex], 'documented');
  end;
  // Den Filter „Nur undokumentiert“ setzt der Browser über die Klasse "done"; hier alles.
  mNodes := TDocFolders.Build(mInput, False);
  mOpen := OpenFolders(mNodes, ACurrent);
  mHtml := TStringBuilder.Create('<ul>');
  try
    mDepth := 0;
    for mIndex := 0 to High(mNodes) do
    begin
      // Liste und details der Ordner schließen, aus denen dieser Knoten herausführt.
      while mDepth > mNodes[mIndex].Depth do
      begin
        mHtml.Append('</ul></details></li>');
        Dec(mDepth);
      end;
      mHtml.Append(FolderItem(mNodes[mIndex], mOpen[mIndex], ACurrent, AProject));
      if mNodes[mIndex].IsFolder then
      begin
        Inc(mDepth);
      end;
    end;
    for mIndex := 1 to mDepth do
    begin
      mHtml.Append('</ul></details></li>');
    end;
    Result := mHtml.Append('</ul>').ToString;
  finally
    mHtml.Free;
  end;
end;

/// <summary>Beide Ansichten der Units AUnits: flach und nach Ordnern; die Schalter über dem Baum wählen per CSS.
/// </summary>
function BothViews(const AUnits: TArray<TJSONObject>; const ACurrent, AProject: string): string;
begin
  Result := '<div class="flat">' + ProjectUnits(AUnits, ACurrent, AProject) + '</div><div class="folders">' +
    FolderList(AUnits, ACurrent, AProject) + '</div>';
end;

/// <summary>Baum nach Projekten gruppiert: Projekte oben mit Abdeckung, Units nur unter dem geöffneten Projekt (24
/// Projekte mit je Tausenden Units würden sonst jede Seite um Megabyte aufblähen).</summary>
function ProjectTree(ATree: TJSONObject; const AProjects: TArray<TJSONObject>; const ACurrent,
  AWanted: string): string;
var
  mUnits: TDictionary<string, TJSONObject>;
  mProject, mUnit: TJSONObject;
  mOpen, mName, mMark: string;
begin
  mOpen := ProjectToOpen(AProjects, AWanted, ACurrent);
  mUnits := TDictionary<string, TJSONObject>.Create;
  try
    for mUnit in TJsonRead.Objects(ATree, 'units') do
    begin
      mUnits.AddOrSetValue(UpperCase(TJsonRead.Text(mUnit, 'name')), mUnit);
    end;
    Result := '<ul class="projects">';
    for mProject in AProjects do
    begin
      mName := TJsonRead.Text(mProject, 'name');
      mMark := '▸ ';
      if SameText(mName, mOpen) then
      begin
        mMark := '▾ ';
      end;
      Result := Result + '<li' + ItemClass('proj', False, Complete(mProject)) + '>' +
        Link('/' + OpenQuery(mName), mMark + mName) + ' <span class="pct">' + PercentText(mProject) + '</span>';
      if SameText(mName, mOpen) then
      begin
        Result := Result + BothViews(ProjectUnitObjects(mProject, mUnits), ACurrent, mName);
      end;
      Result := Result + '</li>';
    end;
    Result := Result + '</ul>';
  finally
    mUnits.Free;
  end;
end;

/// <summary>Projekte im Baum nur bei mehr als einem; sonst flach wie im Fenster.</summary>
function Grouped(ATree: TJSONObject): Boolean;
begin
  Result := (ATree <> nil) and (Length(TJsonRead.Objects(ATree, 'projects')) > 1);
end;

/// <summary>Schalter über dem Baum (#3885): Ordneransicht und „Nur undokumentiert“; cScript merkt sie.</summary>
function ViewSwitches: string;
begin
  Result := '<div class="views"><label><input type="checkbox" id="byFolder"> ' +
    TDocServePages.Escape(cTexts[TDocServePageText.ByFolder].Text) + '</label><label>' +
    '<input type="checkbox" id="undoc"> ' + TDocServePages.Escape(cTexts[TDocServePageText.OnlyUndocumented].Text) +
    '</label></div>';
end;

function NavTree(ATree: TJSONObject; const ACurrent, AOpenProject: string): string;
begin
  if Grouped(ATree) then
  begin
    Result := ProjectTree(ATree, TJsonRead.Objects(ATree, 'projects'), ACurrent, AOpenProject);
  end
  else
  begin
    Result := BothViews(TJsonRead.Objects(ATree, 'units'), ACurrent, '');
  end;
  Result := ViewSwitches + Result;
end;

/// <summary>Suchfeld über dem Baum; ✕ (zurück zur Übersicht) nur mit Suchtext.</summary>
function FindForm(const AQuery: string): string;
begin
  Result := '<form class="find" action="/search" method="get"><input type="search" name="q" value="' +
    TDocServePages.Escape(AQuery) + '" placeholder="' + TDocServePages.Escape(cTexts[TDocServePageText.Search].Text) +
    '">';
  if AQuery <> '' then
  begin
    Result := Result + '<a class="clear" href="/" title="' +
      TDocServePages.Escape(cTexts[TDocServePageText.ClearSearch].Text) + '">✕</a>';
  end;
  Result := Result + '</form>';
end;

class function TDocServePages.Page(const ATitle, AProject: string; ATree: TJSONObject; const ABody, AQuery,
  ACurrentUnit, AOpenProject: string): string;
begin
  Result := '<!DOCTYPE html><html><head><meta charset="utf-8">' +
    '<meta name="viewport" content="width=device-width, initial-scale=1">' +
    '<title>' + Escape(ATitle + ' – ' + AProject) + '</title><style>' + cStyle + '</style></head><body>' +
    '<header><a href="/"><b>' + Escape(AProject) + '</b></a></header>' +
    '<div class="wrap"><nav>' + FindForm(AQuery) + NavTree(ATree, ACurrentUnit, AOpenProject) + '</nav>' +
    cScript + '<main>' + ABody + '</main></div></body></html>';
end;

/// <summary>Tabelle der Projekte mit Abdeckung (nur bei mehreren Projekten, wie der Baum).</summary>
function ProjectTable(ATree: TJSONObject): string;
var
  mProject: TJSONObject;
begin
  Result := '';
  if not Grouped(ATree) then
  begin
    Exit;
  end;
  Result := '<h2>' + TDocServePages.Escape(cTexts[TDocServePageText.Projects].Text) + '</h2><table>';
  for mProject in TJsonRead.Objects(ATree, 'projects') do
  begin
    Result := Result + '<tr><td>' + Link('/' + OpenQuery(TJsonRead.Text(mProject, 'name')),
      TJsonRead.Text(mProject, 'name')) + '</td><td class="pct">' + PercentText(mProject) + '</td><td class="loc">' +
      TDocServePages.Escape(TJsonRead.Text(mProject, 'file')) + '</td></tr>';
  end;
  Result := Result + '</table>';
end;

/// <summary>Zeilen der Units AUnits; AProject hängt "?p=" an die Verweise.</summary>
function UnitRows(const AUnits: TArray<TJSONObject>; const AProject: string): string;
var
  mUnit: TJSONObject;
  mName: string;
begin
  Result := '<table>';
  for mUnit in AUnits do
  begin
    mName := TJsonRead.Text(mUnit, 'name');
    Result := Result + '<tr><td>' + Link(TDocServePages.SymbolUrl(mName, '') + OpenQuery(AProject), mName) +
      '</td><td class="pct">' + PercentText(mUnit) + '</td><td class="loc">' +
      TDocServePages.Escape(TJsonRead.Text(mUnit, 'file')) + '</td></tr>';
  end;
  Result := Result + '</table>';
end;

/// <summary>Units des Projekts AName in der Reihenfolge des Projekts.</summary>
function UnitsOfProject(ATree: TJSONObject; const AName: string): TArray<TJSONObject>;
var
  mProject, mUnit: TJSONObject;
  mNames: TDictionary<string, Boolean>;
  mName: string;
begin
  Result := nil;
  for mProject in TJsonRead.Objects(ATree, 'projects') do
  begin
    if not SameText(TJsonRead.Text(mProject, 'name'), AName) then
    begin
      Continue;
    end;
    mNames := TDictionary<string, Boolean>.Create;
    try
      for mName in TJsonRead.Strings(mProject, 'units') do
      begin
        mNames.AddOrSetValue(UpperCase(mName), True);
      end;
      for mUnit in TJsonRead.Objects(ATree, 'units') do
      begin
        if mNames.ContainsKey(UpperCase(TJsonRead.Text(mUnit, 'name'))) then
        begin
          Result := Result + [mUnit];
        end;
      end;
    finally
      mNames.Free;
    end;
    Exit;
  end;
end;

class function TDocServePages.IndexBody(const AProject: string; ATree: TJSONObject;
  const AOpenProject: string): string;
begin
  Result := '<h1>' + Escape(AProject) + '</h1><p>' + Escape(cTexts[TDocServePageText.Coverage].Text) + ': <b>' +
    PercentText(ATree) + '</b> <span class="muted">' + Escape(cTexts[TDocServePageText.Documented].Fmt(
    [TJsonRead.Int(ATree, 'documented'), TJsonRead.Int(ATree, 'total')])) + '</span></p>';
  if not Grouped(ATree) then
  begin
    Exit(Result + '<h2>' + Escape(cTexts[TDocServePageText.Units].Text) + '</h2>' +
      UnitRows(TJsonRead.Objects(ATree, 'units'), ''));
  end;
  // Alle Units aller Projekte machten die Übersicht zu Megabytes; der Baum und die Suche führen zu jeder.
  Result := Result + ProjectTable(ATree);
  if UnitsOfProject(ATree, AOpenProject) <> nil then
  begin
    Result := Result + '<h2>' + Escape(cTexts[TDocServePageText.Units].Text + ' – ' + AOpenProject) + '</h2>' +
      UnitRows(UnitsOfProject(ATree, AOpenProject), AOpenProject);
  end;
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
  // Doku der Unit (#4023) zwischen Fundort und Typen.
  Result := '<h1>unit ' + Escape(mUnit) + '</h1><p class="loc">' + Escape(TJsonRead.Text(APage, 'file')) + '</p>' +
    DocHtml(TJsonRead.Obj(APage, 'doc')) + ItemTable(cTexts[TDocServePageText.Types].Text, TJsonRead.Objects(APage, 'types'), mUnit, '') +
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
