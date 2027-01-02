/// <summary>Suche über die Einstellungen nach Beschriftung, Schlüssel, Stichwörtern und mit Tippfehlern.</summary>
/// <remarks>
/// Suche über die Einstellungen (#1884, zuerst #1903 für die Übersicht „Atlas“), ohne VCL und ohne Open Tools API.
/// Grundlage ist der Plugin-Katalog; gesucht wird in
/// - der Beschriftung in beiden Sprachen (x-caption, x-captionEn), unabhängig von der Sprache der IDE, dazu in
///   der Beschriftung des Elements auf der Optionsseite, wenn der Aufrufer sie kennt (ALabel),
/// - dem Schlüssel (x-key, z. B. editor.minimap) und seinen Gliedern,
/// - den Synonymen (x-keywords, z. B. „Tooltip“ an editor.hoverTooltip); die eines Hauptschalters gelten
///   abgeschwächt auch für seine Unteroptionen, Tastenkürzel (x-format shortcut) finden „Shortcut“ und „Taste“,
/// - der Beschreibung und der Beschriftung von Bereich und Unterpunkt (schwach).
/// Jedes Wort der Eingabe muss treffen; die Punkte addieren sich. Rangfolge wie in der Vervollständigung (#229):
/// genau, Anfang, Wortanfang, Teilstring, dann Tippfehler (Editierabstand aus Atlas.Text wie #485: ab 4 Zeichen,
/// bis 5 Zeichen einer, sonst zwei).
/// Bei Gleichstand gilt die Reihenfolge des Katalogs. Einstellungen nicht installierter Module (AInstalled)
/// fehlen; Zustände (x-state) ebenso.
/// Mit WithGlobal kommen die globalen Server-Einstellungen (settings.json, z. B. smartIndent.afterEnter) dazu, die nur
/// der Dialog „Weitere globale Einstellungen“ zeigt: Ihr Treffer trägt Global und die Seite des Dialogs; ohne sie
/// fand die Suche über den Optionen solche Einstellungen nie. Pfade, die die Optionsseite selbst zeigt (index.usages)
/// oder die IDE bestimmt (delphiVersion), fehlen wie im Dialog.
/// Annotate ergänzt den Zustand je Treffer nach den aktuellen Werten: geändert, gesperrt mit Grund, Modul aus.
/// StateText fasst ihn mit der Quelle (.atlas, atlas.json) für die Trefferliste zusammen.
/// </remarks>
unit Atlas.IDE.Base.Framework.SettingsTools.Search;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Settings.StoreIo,
  Atlas.Plugin.Settings.Catalog,
  Atlas.Plugin.Settings.Groups;

type
  /// <summary>Treffer der Suche: Einstellung mit Beschriftung, Ort und Zustand.</summary>
  TAtlasSettingHit = record
    /// <summary>Registry-Name (TAtlasPluginSettings.Load/Save).</summary>
    Name: string;
    /// <summary>x-key, z. B. editor.minimap.</summary>
    Key: string;
    /// <summary>Beschriftung in der Sprache der Suche; ohne x-caption der erste Satz der Beschreibung, sonst der
    /// Schlüssel.</summary>
    Caption: string;
    /// <summary>Modulschalter (x-module) des Knotens; '' = Base.</summary>
    Module: string;
    AreaCaption: string;
    /// <summary>Unterpunkt im Baum (x-node); '' = Hauptknoten des Bereichs.</summary>
    NodeCaption: string;
    Score: Integer;
    Experimental: Boolean;
    /// <summary>Boolescher Schnellschalter (#604): in der Palette direkt umschaltbar.</summary>
    QuickToggle: Boolean;
    /// <summary>Pfad in der Projektdatei .atlas bzw. atlas.json, der den Wert im Projekt festlegen kann; '' ohne.
    /// </summary>
    TeamPath: string;
    ProjectPath: string;
    /// <summary>Nach Annotate: vom Standard abweichend.</summary>
    Modified: Boolean;
    /// <summary>Nach Annotate: Grund der Sperre; lrNone ohne.</summary>
    LockReason: TAtlasLockReason;
    /// <summary>Nach Annotate: Beschriftung des sperrenden Hauptschalters.</summary>
    LockMaster: string;
    /// <summary>Nach Annotate: Der Modulschalter des Moduls ist aus.</summary>
    ModuleOff: Boolean;
    /// <summary>Globale Server-Einstellung in settings.json (Key = Pfad): Sie steht im Dialog „Weitere globale
    /// Einstellungen“ auf der Seite Page, nicht auf der Optionsseite.</summary>
    Global: Boolean;
    /// <summary>Seite (x-page) im Dialog der globalen Einstellungen; nur mit Global.</summary>
    Page: string;
    /// <summary>Bereich › Unterpunkt.</summary>
    function Path: string;
  end;

  /// <summary>Ist das Modul mit dem Modulschalter ASwitch installiert? ('' = Base, immer.)</summary>
  TAtlasModuleInstalled = reference to function(const ASwitch: string): Boolean;
  /// <summary>Beschriftung des Elements der Einstellung AName auf der Optionsseite; '' ohne.</summary>
  TAtlasSettingLabel = reference to function(const AName: string): string;

  /// <summary>Was der Aufrufer zur Suche beisteuert; beides darf nil sein.</summary>
  TAtlasSettingsSearchHooks = record
    /// <summary>nil = alle Module.</summary>
    Installed: TAtlasModuleInstalled;
    /// <summary>nil = nur Katalogtexte.</summary>
    LabelOf: TAtlasSettingLabel;
    /// <summary>True: auch globale Server-Einstellungen (settings.json) finden; Create setzt False.</summary>
    WithGlobal: Boolean;
    /// <summary>Hilfen mit AInstalled (welche Module installiert sind) und ALabelOf (Beschriftung auf der
    /// Optionsseite).</summary>
    class function Create(const AInstalled: TAtlasModuleInstalled;
      const ALabelOf: TAtlasSettingLabel): TAtlasSettingsSearchHooks; static;
  end;

  TAtlasSettingsSearch = class
  public const
    cScoreExact = 1000;
    cScorePrefix = 800;
    cScoreWordStart = 700;
    cScoreKeyPart = 750;
    cScoreKeyPartPrefix = 650;
    cScoreSubstring = 500;
    cScoreKeySubstring = 450;
    cScoreKeyword = 700;
    cScoreKeywordPrefix = 550;
    cScoreInheritedKeyword = 350;
    cScoreInheritedPrefix = 250;
    cScoreDescription = 200;
    cScoreTypo = 150;
    /// <summary>Zwei vertauschte Nachbarbuchstaben (minimpa für minimap): näher als andere Tippfehler.</summary>
    cScoreSwap = 160;
    cScorePlace = 120;
  private
    /// <summary>Punkte, wenn AWord in AText vorkommt (am Wortanfang mehr); 0 ohne Treffer.</summary>
    class function TextScore(const AWord, AText: string): Integer; static;
    /// <summary>Punkte, wenn AWord im Schlüssel AKey oder einem seiner Teile vorkommt; 0 ohne Treffer.</summary>
    class function KeyScore(const AWord, AKey: string): Integer; static;
    /// <summary>Punkte, wenn AWord eines der Stichwörter AKeywords trifft; 0 ohne Treffer.</summary>
    class function KeywordScore(const AWord: string; const AKeywords: TArray<string>;
      AInherited: Boolean): Integer; static;
    /// <summary>Punkte, wenn AWord bis auf einen oder zwei Tippfehler einem Wort aus ATexts gleicht; 0 sonst.</summary>
    class function TypoScore(const AWord: string; const ATexts: TArray<string>): Integer; static;
    /// <summary>Punkte eines Suchworts für den Eintrag AEntry: das beste Ergebnis über Beschriftung, Schlüssel und
    /// Stichwörter.</summary>
    class function WordScore(const AWord: string; const AEntry: TAtlasCatalogEntry; const ALabel: string;
      const AInherited: TArray<string>; const APlace: string): Integer; static;
    /// <summary>Stichwörter der Hauptschalter über der Einstellung AName, damit ihre Kinder mitgefunden
    /// werden.</summary>
    class function InheritedKeywords(ACatalog: TAtlasSettingsCatalog; AGroups: TAtlasSettingsGroups;
      const AName: string): TArray<string>; static;
    /// <summary>Treffer für AEntry mit Beschriftung, Schlüssel und Ort auf der Optionsseite, noch ohne
    /// Punkte.</summary>
    class function HitOf(ACatalog: TAtlasSettingsCatalog; AGroups: TAtlasSettingsGroups;
      const AEntry: TAtlasCatalogEntry; AEnglish: Boolean; const ALabel: string): TAtlasSettingHit; static;
    /// <summary>Gehört AEntry in die Treffer? Plugin-Einstellungen immer, globale nur mit AWithGlobal und ohne die
    /// Pfade in AManaged (TAtlasSettingsScopes.IdeManagedPaths, wie im Dialog); Zustände nie.</summary>
    class function Searchable(const AEntry: TAtlasCatalogEntry; AWithGlobal: Boolean;
      const AManaged: TArray<string>): Boolean; static;
    /// <summary>Treffer nach Punkten absteigend sortieren, bei Gleichstand in Katalogreihenfolge.</summary>
    class procedure SortHits(var AHits: TArray<TAtlasSettingHit>); static;
  public
    /// <summary>Wörter der Eingabe in Kleinbuchstaben; Trennzeichen sind Leerzeichen.</summary>
    class function Words(const AText: string): TArray<string>; static;
    /// <summary>Punkte der Einstellung für AText (alle Wörter müssen treffen); 0 = kein Treffer.</summary>
    class function Score(ACatalog: TAtlasSettingsCatalog; AGroups: TAtlasSettingsGroups; AIndex: Integer;
      const AText, ALabel: string): Integer; static;
    /// <summary>Plugin-Einstellungen (ohne Zustände) zu AText, beste zuerst, bei Gleichstand in
    /// Katalogreihenfolge; höchstens AMax. Leerer Text: keine Treffer. AHooks: installierte Module und
    /// Beschriftungen der Optionsseite.</summary>
    class function Find(ACatalog: TAtlasSettingsCatalog; AGroups: TAtlasSettingsGroups; const AText: string;
      AEnglish: Boolean; AMax: Integer; const AHooks: TAtlasSettingsSearchHooks): TArray<TAtlasSettingHit>;
      overload; static;
    /// <summary>Wie oben, ohne Haken: alle Module, nur Katalogtexte.</summary>
    class function Find(ACatalog: TAtlasSettingsCatalog; AGroups: TAtlasSettingsGroups; const AText: string;
      AEnglish: Boolean; AMax: Integer): TArray<TAtlasSettingHit>; overload; static;
    /// <summary>Zustand der Treffer nach ASettings: geändert, gesperrt (Grund, Hauptschalter), Modul aus.</summary>
    class procedure Annotate(ACatalog: TAtlasSettingsCatalog; AGroups: TAtlasSettingsGroups;
      const ASettings: TAtlasPluginSettings; var AHits: TArray<TAtlasSettingHit>; AEnglish: Boolean); static;
    /// <summary>Zustand als kurzer Text in der Sprache der Oberfläche, z. B. „● geändert · experimentell“;
    /// '' ohne Besonderheit.</summary>
    class function StateText(const AHit: TAtlasSettingHit): string; static;
    /// <summary>Beschriftung von AEntry in der gewünschten Sprache mit Rückfall auf die andere, die
    /// Beschreibung (erster Satz) und den Schlüssel.</summary>
    class function CaptionOf(const AEntry: TAtlasCatalogEntry; AEnglish: Boolean): string; static;
    /// <summary>Anzeigename des Moduls mit Schalter ASwitch (Module eines Treffers): ANameOf (darf nil sein),
    /// sonst der Schalter; ohne Schalter „Base“.</summary>
    class function ModuleCaption(const ASwitch: string; const ANameOf: TFunc<string, string>): string; static;
  end;

implementation

uses
  System.StrUtils,
  Atlas.Text.Fuzzy,
  Atlas.Plugin.Settings.History,
  Atlas.Plugin.Settings.NodeScope,
  Atlas.IDE.Base.Framework.SettingsTools.Transfer,
  Atlas.Plugin.Settings.Experimental,
  Atlas.Plugin.Settings.ModuleSwitches,
  Atlas.Plugin.Settings.Scopes,
  Atlas.Plugin.Settings.PageNames,
  Atlas.Plugin.Localization.Language;

{$SCOPEDENUMS ON}

type
  /// <summary>Benutzertexte dieser Unit (#1458).</summary>
  TSearchText = (Modified, Experimental, LockedBy, LockedExperimental, ModuleOff, Team, Project, Separator,
    GlobalPlace);
{$SCOPEDENUMS OFF}

const
  cTexts: array[TSearchText] of TAtlasUiText = (
    (De: '● geändert'; En: '● modified'),
    (De: 'experimentell'; En: 'experimental'),
    (De: 'gesperrt: %s ist aus'; En: 'locked: %s is off'),
    (De: 'gesperrt: experimentelle Funktionen aus'; En: 'locked: experimental features off'),
    (De: 'Modul aus'; En: 'module off'),
    (De: 'auch im Projekt (.atlas: %s)'; En: 'also in the project (.atlas: %s)'),
    (De: 'auch im Projekt (atlas.json: %s)'; En: 'also in the project (atlas.json: %s)'),
    (De: ' · '; En: ' · '),
    (De: 'Server › Weitere globale Einstellungen'; En: 'Server › More global settings'));

  /// <summary>Synonyme jedes Tastenkürzels (x-format shortcut).</summary>
  cShortcutKeywords: array[0..4] of string = ('shortcut', 'hotkey', 'taste', 'tastenkürzel', 'key'); // german-ok Suchwort

/// <summary>Erster Satz von AText (bis „. “).</summary>
function FirstSentence(const AText: string): string;
var
  mIndex: Integer;
begin
  Result := AText;
  mIndex := Pos('. ', Result);
  if mIndex > 0 then
  begin
    Result := Copy(Result, 1, mIndex - 1);
  end;
end;

/// <summary>Zerlegt AText an Leerzeichen, Punkt, Bindestrich, Schrägstrich und Klammern in Wörter.</summary>
function SplitWords(const AText: string): TArray<string>;
begin
  Result := LowerCase(AText).Split([' ', '.', '-', '/', '(', ')', ',', ':', '„', '“', '"'],
    TStringSplitOptions.ExcludeEmpty);
end;

{ TAtlasSettingHit }

function TAtlasSettingHit.Path: string;
begin
  Result := AreaCaption;
  if NodeCaption <> '' then
  begin
    Result := Result + ' › ' + NodeCaption;
  end;
end;

{ TAtlasSettingsSearchHooks }

class function TAtlasSettingsSearchHooks.Create(const AInstalled: TAtlasModuleInstalled;
  const ALabelOf: TAtlasSettingLabel): TAtlasSettingsSearchHooks;
begin
  Result.Installed := AInstalled;
  Result.LabelOf := ALabelOf;
  Result.WithGlobal := False;
end;

{ TAtlasSettingsSearch }

class function TAtlasSettingsSearch.TextScore(const AWord, AText: string): Integer;
var
  mText, mPart: string;
begin
  mText := LowerCase(AText);
  if (mText = '') or (Pos(AWord, mText) = 0) then
  begin
    Exit(0);
  end;
  if mText = AWord then
  begin
    Exit(cScoreExact);
  end;
  if StartsStr(AWord, mText) then
  begin
    Exit(cScorePrefix);
  end;
  for mPart in SplitWords(mText) do
  begin
    if StartsStr(AWord, mPart) then
    begin
      Exit(cScoreWordStart);
    end;
  end;
  Result := cScoreSubstring;
end;

class function TAtlasSettingsSearch.KeyScore(const AWord, AKey: string): Integer;
var
  mKey, mPart: string;
begin
  mKey := LowerCase(AKey);
  if (mKey = '') or (Pos(AWord, mKey) = 0) then
  begin
    Exit(0);
  end;
  if mKey = AWord then
  begin
    Exit(cScoreExact);
  end;
  Result := cScoreKeySubstring;
  for mPart in mKey.Split(['.']) do
  begin
    if mPart = AWord then
    begin
      Exit(cScoreKeyPart);
    end;
    if StartsStr(AWord, mPart) then
    begin
      Result := cScoreKeyPartPrefix;
    end;
  end;
end;

class function TAtlasSettingsSearch.KeywordScore(const AWord: string; const AKeywords: TArray<string>;
  AInherited: Boolean): Integer;
var
  mKeyword: string;
begin
  Result := 0;
  for mKeyword in AKeywords do
  begin
    if SameText(mKeyword, AWord) then
    begin
      if AInherited then
      begin
        Exit(cScoreInheritedKeyword);
      end;
      Exit(cScoreKeyword);
    end;
    if StartsText(AWord, mKeyword) then
    begin
      if AInherited then
      begin
        Result := cScoreInheritedPrefix;
      end
      else
      begin
        Result := cScoreKeywordPrefix;
      end;
    end;
  end;
end;

class function TAtlasSettingsSearch.InheritedKeywords(ACatalog: TAtlasSettingsCatalog;
  AGroups: TAtlasSettingsGroups; const AName: string): TArray<string>;
var
  mName: string;
  mIndex: Integer;
begin
  Result := nil;
  for mName in AGroups.AncestorsOf(AName) do
  begin
    mIndex := ACatalog.IndexOfName(mName);
    if mIndex >= 0 then
    begin
      Result := Result + ACatalog[mIndex].Keywords;
    end;
  end;
  mIndex := ACatalog.IndexOfName(AName);
  if (mIndex >= 0) and (ACatalog[mIndex].Format = 'shortcut') then
  begin
    for mName in cShortcutKeywords do
    begin
      Result := Result + [mName];
    end;
  end;
end;

class function TAtlasSettingsSearch.HitOf(ACatalog: TAtlasSettingsCatalog; AGroups: TAtlasSettingsGroups;
  const AEntry: TAtlasCatalogEntry; AEnglish: Boolean; const ALabel: string): TAtlasSettingHit;
var
  mNode: string;
begin
  Result := Default(TAtlasSettingHit);
  Result.Name := AEntry.Name;
  Result.Key := AEntry.Key;
  Result.Caption := ALabel;
  if Result.Caption = '' then
  begin
    Result.Caption := CaptionOf(AEntry, AEnglish);
  end;
  Result.Module := TAtlasSettingsNodeScope.ModuleOf(ACatalog, AGroups, AEntry.Name);
  Result.AreaCaption := ACatalog.AreaCaption(AEntry.Area, AEnglish);
  mNode := AGroups.NodeOf(AEntry.Name);
  if mNode <> '' then
  begin
    Result.NodeCaption := AGroups.NodeCaption(mNode, AEnglish);
  end;
  Result.Experimental := AGroups.IsExperimental(AEntry.Name);
  Result.QuickToggle := AEntry.QuickToggle and (AEntry.Kind = akBoolean);
  Result.TeamPath := AEntry.TeamPath;
  Result.ProjectPath := AEntry.ProjectPath;
  if AEntry.Source = asGlobal then
  begin
    // Ort im Dialog „Weitere globale Einstellungen“ statt Bereich und Unterpunkt der Optionsseite.
    Result.Global := True;
    Result.Module := '';
    Result.Page := AEntry.Page;
    Result.AreaCaption := TAtlasTextLanguage.Pick(cTexts[TSearchText.GlobalPlace].De,
      cTexts[TSearchText.GlobalPlace].En, AEnglish);
    Result.NodeCaption := TAtlasSettingsPageNames.Caption(AEntry.Page, AEnglish);
    Result.QuickToggle := False;
  end;
end;

class function TAtlasSettingsSearch.Searchable(const AEntry: TAtlasCatalogEntry; AWithGlobal: Boolean;
  const AManaged: TArray<string>): Boolean;
var
  mPath: string;
begin
  Result := not AEntry.State;
  if not Result or (AEntry.Source = asPlugin) then
  begin
    Exit;
  end;
  Result := AWithGlobal;
  if not Result then
  begin
    Exit;
  end;
  for mPath in AManaged do
  begin
    // Wie TAtlasSettingsSchema.ForScope: auch ein Objekt mit einem solchen Glied (vcs.git mit vcs.git.path) fehlt.
    if SameText(AEntry.Name, mPath) or StartsText(mPath + '.', AEntry.Name) or
      StartsText(AEntry.Name + '.', mPath) then
    begin
      Exit(False);
    end;
  end;
end;

/// <summary>Unterscheiden sich AWord und APart (ohne Groß-/Kleinschreibung) nur durch zwei vertauschte
/// Nachbarbuchstaben?</summary>
function SwappedOnce(const AWord, APart: string): Boolean;
var
  mWord, mPart: string;
  mIndex: Integer;
begin
  Result := False;
  mWord := LowerCase(AWord);
  mPart := LowerCase(APart);
  if (Length(mWord) <> Length(mPart)) or (mWord = mPart) then
  begin
    Exit;
  end;
  for mIndex := 1 to Length(mWord) - 1 do
  begin
    if mWord[mIndex] <> mPart[mIndex] then
    begin
      Result := (mWord[mIndex] = mPart[mIndex + 1]) and (mWord[mIndex + 1] = mPart[mIndex]) and
        (Copy(mWord, mIndex + 2, MaxInt) = Copy(mPart, mIndex + 2, MaxInt));
      Exit;
    end;
  end;
end;

const
  /// <summary>Kürzere Wortteile vergleicht die Tippfehlersuche nicht.</summary>
  cMinTypoPartLength = 3;

/// <summary>Tippfehlerwertung für einen Wortteil: ganzes Wort oder sein gleich langer Anfang
/// („minimpa“ → „minimap“, „hovr“ → „hover…“); 0 ohne Treffer.</summary>
function PartTypoScore(const AWord, APart: string; ALimit: Integer): Integer;
var
  mHead: string;
begin
  Result := 0;
  if Length(APart) < cMinTypoPartLength then
  begin
    Exit;
  end;
  mHead := Copy(APart, 1, Length(AWord));
  if SwappedOnce(AWord, APart) or SwappedOnce(AWord, mHead) then
  begin
    Result := TAtlasSettingsSearch.cScoreSwap;
  end
  else if (TTextFuzzy.EditDistance(AWord, APart, ALimit) <= ALimit) or
    (TTextFuzzy.EditDistance(AWord, mHead, ALimit) <= ALimit) then
  begin
    Result := TAtlasSettingsSearch.cScoreTypo;
  end;
end;

class function TAtlasSettingsSearch.TypoScore(const AWord: string; const ATexts: TArray<string>): Integer;
const
  /// <summary>Kürzere Wörter gelten nie als Tippfehler; bis cShortWord ist nur ein Fehler erlaubt, sonst zwei.
  /// </summary>
  cMinWord = 4;
  cShortWord = 5;
var
  mText, mPart: string;
  mLimit, mScore: Integer;
begin
  Result := 0;
  if Length(AWord) < cMinWord then
  begin
    Exit;
  end;
  mLimit := 2;
  if Length(AWord) <= cShortWord then
  begin
    mLimit := 1;
  end;
  for mText in ATexts do
  begin
    for mPart in SplitWords(mText) do
    begin
      mScore := PartTypoScore(AWord, mPart, mLimit);
      if mScore = cScoreSwap then
      begin
        Exit(cScoreSwap);
      end;
      if mScore > Result then
      begin
        Result := mScore;
      end;
    end;
  end;
end;

/// <summary>Größere der beiden Zahlen.</summary>
function Larger(ALeft, ARight: Integer): Integer;
begin
  Result := ALeft;
  if ARight > Result then
  begin
    Result := ARight;
  end;
end;

class function TAtlasSettingsSearch.WordScore(const AWord: string; const AEntry: TAtlasCatalogEntry;
  const ALabel: string; const AInherited: TArray<string>; const APlace: string): Integer;
var
  mTexts: TArray<string>;
begin
  Result := Larger(TextScore(AWord, AEntry.Caption), TextScore(AWord, AEntry.CaptionEn));
  Result := Larger(Result, TextScore(AWord, ALabel));
  Result := Larger(Result, KeyScore(AWord, AEntry.Key));
  Result := Larger(Result, KeywordScore(AWord, AEntry.Keywords, False));
  Result := Larger(Result, KeywordScore(AWord, AInherited, True));
  if Result > 0 then
  begin
    Exit;
  end;
  if Pos(AWord, LowerCase(AEntry.Description)) > 0 then
  begin
    Exit(cScoreDescription);
  end;
  mTexts := Copy(AEntry.Keywords);
  Insert([AEntry.Caption, AEntry.CaptionEn, ALabel, AEntry.Key], mTexts, 0);
  Result := TypoScore(AWord, mTexts);
  if (Result = 0) and (Pos(AWord, LowerCase(APlace)) > 0) then
  begin
    Result := cScorePlace;
  end;
end;

class procedure TAtlasSettingsSearch.SortHits(var AHits: TArray<TAtlasSettingHit>);
var
  mIndex, mPlace: Integer;
  mHit: TAtlasSettingHit;
begin
  // Einfügen von hinten: stabil, bei gleicher Punktzahl bleibt die Katalogreihenfolge.
  for mIndex := 1 to High(AHits) do
  begin
    mHit := AHits[mIndex];
    mPlace := mIndex;
    while (mPlace > 0) and (AHits[mPlace - 1].Score < mHit.Score) do
    begin
      AHits[mPlace] := AHits[mPlace - 1];
      Dec(mPlace);
    end;
    AHits[mPlace] := mHit;
  end;
end;

class function TAtlasSettingsSearch.Words(const AText: string): TArray<string>;
begin
  Result := LowerCase(Trim(AText)).Split([' '], TStringSplitOptions.ExcludeEmpty);
end;

/// <summary>Bereich, Unterpunkt und Seite der Einstellung AEntry, wie sie in der Sprache heißen.</summary>
function PlaceText(ACatalog: TAtlasSettingsCatalog; AGroups: TAtlasSettingsGroups; const AEntry: TAtlasCatalogEntry;
  AEnglish: Boolean): string;
begin
  Result := ACatalog.AreaCaption(AEntry.Area, AEnglish) + ' ' +
    AGroups.NodeCaption(AGroups.NodeOf(AEntry.Name), AEnglish) + ' ' +
    TAtlasSettingsPageNames.Caption(AEntry.Page, AEnglish);
end;

class function TAtlasSettingsSearch.Score(ACatalog: TAtlasSettingsCatalog; AGroups: TAtlasSettingsGroups;
  AIndex: Integer; const AText, ALabel: string): Integer;
var
  mEntry: TAtlasCatalogEntry;
  mWord, mPlace: string;
  mInherited: TArray<string>;
  mPoints: Integer;
begin
  Result := 0;
  mEntry := ACatalog[AIndex];
  mInherited := InheritedKeywords(ACatalog, AGroups, mEntry.Name);
  mPlace := PlaceText(ACatalog, AGroups, mEntry, False) + ' ' + PlaceText(ACatalog, AGroups, mEntry, True);
  for mWord in Words(AText) do
  begin
    mPoints := WordScore(mWord, mEntry, ALabel, mInherited, mPlace);
    if mPoints = 0 then
    begin
      Exit(0);
    end;
    Inc(Result, mPoints);
  end;
end;

class function TAtlasSettingsSearch.Find(ACatalog: TAtlasSettingsCatalog; AGroups: TAtlasSettingsGroups;
  const AText: string; AEnglish: Boolean; AMax: Integer; const AHooks: TAtlasSettingsSearchHooks):
  TArray<TAtlasSettingHit>;
var
  mIndex, mScore: Integer;
  mEntry: TAtlasCatalogEntry;
  mHit: TAtlasSettingHit;
  mLabel: string;
  mManaged: TArray<string>;
begin
  Result := nil;
  if Length(Words(AText)) = 0 then
  begin
    Exit;
  end;
  mManaged := nil;
  if AHooks.WithGlobal then
  begin
    mManaged := TAtlasSettingsScopes.IdeManagedPaths;
  end;
  for mIndex := 0 to ACatalog.Count - 1 do
  begin
    mEntry := ACatalog[mIndex];
    if not Searchable(mEntry, AHooks.WithGlobal, mManaged) then
    begin
      Continue;
    end;
    mLabel := '';
    if Assigned(AHooks.LabelOf) then
    begin
      mLabel := AHooks.LabelOf(mEntry.Name);
    end;
    mScore := Score(ACatalog, AGroups, mIndex, AText, mLabel);
    if mScore = 0 then
    begin
      Continue;
    end;
    mHit := HitOf(ACatalog, AGroups, mEntry, AEnglish, mLabel);
    if Assigned(AHooks.Installed) and (mHit.Module <> '') and not AHooks.Installed(mHit.Module) then
    begin
      Continue;
    end;
    mHit.Score := mScore;
    Result := Result + [mHit];
  end;
  SortHits(Result);
  if Length(Result) > AMax then
  begin
    SetLength(Result, Larger(AMax, 0));
  end;
end;

class function TAtlasSettingsSearch.Find(ACatalog: TAtlasSettingsCatalog; AGroups: TAtlasSettingsGroups;
  const AText: string; AEnglish: Boolean; AMax: Integer): TArray<TAtlasSettingHit>;
begin
  Result := Find(ACatalog, AGroups, AText, AEnglish, AMax, TAtlasSettingsSearchHooks.Create(nil, nil));
end;

class procedure TAtlasSettingsSearch.Annotate(ACatalog: TAtlasSettingsCatalog; AGroups: TAtlasSettingsGroups;
  const ASettings: TAtlasPluginSettings; var AHits: TArray<TAtlasSettingHit>; AEnglish: Boolean);
var
  mStore: IAtlasMemorySettingsStore;
  mModified: TArray<string>;
  mSwitches: TArray<TAtlasModuleSwitch>;
  mLock: TAtlasSettingsLock;
  mIndex, mMaster: Integer;
  mExperimentalOn: Boolean;
begin
  mStore := TAtlasMemorySettingsStore.FromSettings(ASettings);
  mModified := TAtlasSettingsTransfer.ModifiedNames(ACatalog, ASettings);
  mSwitches := TAtlasModuleSwitches.Read(ACatalog);
  mExperimentalOn := mStore.ReadInteger(TAtlasExperimental.cMasterName, 0) <> 0;
  for mIndex := 0 to High(AHits) do
  begin
    // Globale Server-Einstellungen: Wert und Sperre kennt nur der Dialog der globalen Einstellungen.
    if AHits[mIndex].Global then
    begin
      Continue;
    end;
    AHits[mIndex].Modified := MatchText(AHits[mIndex].Name, mModified);
    AHits[mIndex].ModuleOff := (AHits[mIndex].Module <> '') and
      not TAtlasModuleSwitches.IsOn(ASettings, mSwitches, AHits[mIndex].Module);
    mLock := AGroups.LockOf(AHits[mIndex].Name,
      function(const AName: string): Boolean
      begin
        Result := mStore.ReadInteger(AName, 1) <> 0;
      end, mExperimentalOn);
    AHits[mIndex].LockReason := mLock.Reason;
    AHits[mIndex].LockMaster := '';
    mMaster := ACatalog.IndexOfName(mLock.Master);
    if mLock.Locked and (mMaster >= 0) then
    begin
      AHits[mIndex].LockMaster := CaptionOf(ACatalog[mMaster], AEnglish);
    end;
  end;
end;

class function TAtlasSettingsSearch.StateText(const AHit: TAtlasSettingHit): string;
var
  mParts: TArray<string>;
begin
  mParts := nil;
  if AHit.Modified then
  begin
    mParts := mParts + [cTexts[TSearchText.Modified].Text];
  end;
  if AHit.Experimental then
  begin
    mParts := mParts + [cTexts[TSearchText.Experimental].Text];
  end;
  if AHit.ModuleOff then
  begin
    mParts := mParts + [cTexts[TSearchText.ModuleOff].Text];
  end
  else if AHit.LockReason = lrExperimental then
  begin
    mParts := mParts + [cTexts[TSearchText.LockedExperimental].Text];
  end
  else if AHit.LockReason = lrMasterOff then
  begin
    mParts := mParts + [cTexts[TSearchText.LockedBy].Fmt([AHit.LockMaster])];
  end;
  if AHit.TeamPath <> '' then
  begin
    mParts := mParts + [cTexts[TSearchText.Team].Fmt([AHit.TeamPath])];
  end
  else if AHit.ProjectPath <> '' then
  begin
    mParts := mParts + [cTexts[TSearchText.Project].Fmt([AHit.ProjectPath])];
  end;
  Result := string.Join(cTexts[TSearchText.Separator].Text, mParts);
end;

class function TAtlasSettingsSearch.ModuleCaption(const ASwitch: string; const ANameOf: TFunc<string, string>):
  string;
begin
  if ASwitch = '' then
  begin
    Result := 'Base';
    Exit;
  end;
  Result := '';
  if Assigned(ANameOf) then
  begin
    Result := ANameOf(ASwitch);
  end;
  if Result = '' then
  begin
    Result := ASwitch;
  end;
end;

class function TAtlasSettingsSearch.CaptionOf(const AEntry: TAtlasCatalogEntry; AEnglish: Boolean): string;
begin
  if AEnglish then
  begin
    Result := AEntry.CaptionEn;
    if Result = '' then
    begin
      Result := AEntry.Caption;
    end;
  end
  else
  begin
    Result := AEntry.Caption;
    if Result = '' then
    begin
      Result := AEntry.CaptionEn;
    end;
  end;
  if Result = '' then
  begin
    Result := FirstSentence(AEntry.Description);
  end;
  if Result = '' then
  begin
    Result := AEntry.Key;
  end;
end;

initialization
  TAtlasTextLanguage.AddTable('Atlas.IDE.Base.Framework.SettingsTools.Search', cTexts);

end.
