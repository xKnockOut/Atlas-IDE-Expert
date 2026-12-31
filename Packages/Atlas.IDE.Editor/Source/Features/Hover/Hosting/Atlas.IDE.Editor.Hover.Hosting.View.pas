/// <summary>Inhalt des Hover-Tooltips ohne VCL: gezeigte Daten, Schalter, Aktionen unter Problemen und
/// Erklärungen.</summary>
/// <remarks>
/// Inhalt des Hover-Tooltips ohne VCL: was er zeigt (TAtlasHoverView), die
/// Schalter der published-Mitglieder (#110), die Aktionen unter Problemen
/// (#621, #896) und die Erklärungen zu Compilermeldungen (#54). Den Satz
/// rechnet Atlas.IDE.Editor.Hover.Hosting.Layout.
/// Beispiele aus dem Regelkatalog (#145): Examples hat je Problem den Katalogtext;
/// ist seine Id gesetzt, zeigt der Satz Beschreibung und Beispiel falsch/richtig
/// über der Aktionszeile und der Link heißt „Beispiel ausblenden“.
/// Aus dem Inhalt folgen die Texte des Satzes (Art, Konfidenzen, angebotene Links), der Sprechtext und ob das Fenster
/// die volle Breite braucht.</remarks>
unit Atlas.IDE.Editor.Hover.Hosting.View;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.Hover.Contract,
  Atlas.IDE.Editor.Hover.Contract.Rules,
  Atlas.Plugin.Problems.Contract,
  Atlas.Plugin.Problems.Explanation,
  Atlas.Plugin.Documentation.Contract,
  Atlas.Plugin.Hover.Contract.DebugValue,
  Atlas.IDE.Editor.Hover.Hosting.Texts;

type
  {$SCOPEDENUMS ON}
  TAtlasHoverAction = (Navigate, Usages, Copy, Help);
  /// <summary>Schalter der published-Mitglieder (#110): geerbte zeigen, nur mit Vorgabe, Abschnitte zu- bzw.
  /// aufklappen, alle Zeilen zeigen. Mitgliedertabelle (#3076): zwischen published-Ansicht und allen Mitgliedern
  /// wechseln, Methoden aufklappen, alle Felder und Properties zeigen.</summary>
  TAtlasHoverPublishedToggle = (ShowInherited, OnlyDefaults, Properties, Events, MoreProperties, MoreEvents,
    TypeMembers, TypeMethods, MoreTypeMembers);
  {$SCOPEDENUMS OFF}

  /// <summary>Index der Klickfläche ProblemAction (#621): Problem in View.Problems, Aktion und Stelle AItem in
  /// Problem.Related (Aktion Related, #896; 0 bis cMaxRelated - 1).</summary>
  TAtlasHoverProblemActionCode = record
  public
    const
      /// <summary>Höchstens so viele weitere Stellen je Problem im Hover (#896).</summary>
      cMaxRelated = 64;
    /// <summary>Index der Klickfläche zu Problem AProblem, Aktion AAction und weiterer Stelle AItem.</summary>
    class function Encode(AProblem: Integer; AAction: TAtlasHoverProblemAction; AItem: Integer): Integer; overload;
      static;
    /// <summary>Index der Klickfläche zu Problem AProblem und Aktion AAction, ohne weitere Stelle.</summary>
    class function Encode(AProblem: Integer; AAction: TAtlasHoverProblemAction): Integer; overload; static;
    /// <summary>Zerlegt den Index ACode in Problem, Aktion und weitere Stelle.</summary>
    class procedure Decode(ACode: Integer; out AProblem: Integer; out AAction: TAtlasHoverProblemAction;
      out AItem: Integer); overload; static;
    /// <summary>Zerlegt den Index ACode in Problem und Aktion.</summary>
    class procedure Decode(ACode: Integer; out AProblem: Integer; out AAction: TAtlasHoverProblemAction); overload;
      static;
  end;

  /// <summary>Frage an die Komposition, ob „Fehlalarm melden …“ (#2604) gerade angeboten wird (das Modul
  /// Prüfregeln ist angemeldet und die Funktion an); setzt die Komposition der Navigation. Ohne Quelle: nicht
  /// angeboten.</summary>
  TAtlasHoverFalseAlarm = class
  private class var
    FSource: TFunc<Boolean>;
  public
    /// <summary>Wird „Fehlalarm melden …“ gerade angeboten? Ohne Quelle nicht.</summary>
    class function Offered: Boolean; static;
    /// <summary>Frage der Komposition; nil = nie angeboten.</summary>
    class property Source: TFunc<Boolean> read FSource write FSource;
  end;

  /// <summary>Erklärung eines Problems aus dem Katalog (#54).</summary>
  TAtlasHoverExplanation = record
    /// <summary>Es gibt einen Katalogeintrag: Link „Erklären“.</summary>
    Known: Boolean;
    /// <summary>Typische Ursache einer Compilermeldung; '' ohne.</summary>
    Cause: string;
    /// <summary>Link ins DocWiki; '' ohne.</summary>
    DocWiki: string;
  end;

  /// <summary>Was der Tooltip zeigt: Inhalt, Pfad und Zustand.</summary>
  TAtlasHoverView = record
    Data: TAtlasHoverData;
    Path: TArray<TAtlasHoverPathItem>;
    Pinned: Boolean;
    CanGoBack: Boolean;
    /// <summary>Anzahl der Verwendungen, wenn bekannt; sonst -1.</summary>
    UsagesCount: Integer;
    /// <summary>Probleme an der Mausposition (#398).</summary>
    Problems: TArray<TAtlasProblem>;
    /// <summary>Erklärungen in der Reihenfolge von Problems (#54); nil ohne (hover.explainMessages aus).</summary>
    Explanations: TArray<TAtlasHoverExplanation>;
    /// <summary>Katalogtext je Problem (#145), gleicher Index wie Problems; aufgeklappt, wenn Id gesetzt ist.
    /// </summary>
    Examples: TArray<TAtlasRuleExplanation>;
    /// <summary>Je Problem: fehlgeschlagener Test mit erwartetem und erhaltenem Wert (#1779), gleicher Index wie
    /// Problems; nil ohne.</summary>
    Comparisons: TArray<Boolean>;
    /// <summary>Wert des Ausdrucks unter der Maus im angehaltenen Debugger (#891).</summary>
    DebugValue: TAtlasDebugValue;
    /// <summary>Anzeige der XMLDoc (#654): Angabe des Servers bzw. Einstellungen des Plugins.</summary>
    Display: TAtlasDocDisplay;
    /// <summary>published-Mitglieder (#110): geerbte ausblenden, nur Properties mit Vorgabe, Abschnitte
    /// zugeklappt, alle Zeilen statt der ersten.</summary>
    HideInherited: Boolean;
    OnlyDefaults: Boolean;
    PropertiesCollapsed: Boolean;
    EventsCollapsed: Boolean;
    AllProperties: Boolean;
    AllEvents: Boolean;
    /// <summary>Mitgliedertabelle (#3076): bei Komponenten statt der published-Ansicht, Methoden aufgeklappt, alle
    /// Felder und Properties.</summary>
    AllMembersView: Boolean;
    TypeMethodsOpen: Boolean;
    AllTypeMembers: Boolean;
    /// <summary>Inhalt zu AData ohne Probleme und Debug-Wert; Verwendungen noch unbekannt.</summary>
    class function Create(const AData: TAtlasHoverData): TAtlasHoverView; static;
    /// <summary>Schaltet den Schalter AToggle der published-Mitglieder um (#110).</summary>
    procedure Toggle(AToggle: TAtlasHoverPublishedToggle);
    /// <summary>Zeigt der Tooltip die Mitgliedertabelle (#3076) statt der published-Ansicht?</summary>
    function TypeMembersShown: Boolean;
    /// <summary>Ist Beschreibung und Beispiel unter Problem AProblem aufgeklappt (#145)?</summary>
    function ExampleShown(AProblem: Integer): Boolean;
    /// <summary>Lässt sich unter Problem AProblem erwartet und erhalten vergleichen (#1779)?</summary>
    function CanCompare(AProblem: Integer): Boolean;
    /// <summary>Reihenfolge der Probleme im Hover (Indizes in Problems): Fehler zuerst, sonst wie geliefert (#909).
    /// </summary>
    function ProblemOrder: TArray<Integer>;
    /// <summary>Texte des Satzes: die der Sprache, dazu Art und Konfidenzen dieses Inhalts sowie die Links „Fehlalarm
    /// melden …“ und „Pfad zeigen“ (problems.findingPath), wenn sie angeboten werden.</summary>
    function Texts: TAtlasHoverTexts;
    /// <summary>Text für die Sprachausgabe (#447): Wert im Debugger, Deklaration und Anfang der Doku.</summary>
    function SpokenText: string;
    /// <summary>Braucht der Inhalt die volle Breite (Doku, Kette, Fundort, Pfad, published-Mitglieder)?</summary>
    function NeedsFullWidth: Boolean;
  end;

implementation

uses
  Atlas.Plugin.Localization.Strings,
  Atlas.Plugin.Editor.Settings;

const
  /// <summary>So viele Zeichen der Doku liest die Sprachausgabe mit vor.</summary>
  cSpokenDocChars = 300;

{ TAtlasHoverFalseAlarm }

class function TAtlasHoverFalseAlarm.Offered: Boolean;
begin
  Result := Assigned(FSource) and FSource();
end;

{ TAtlasHoverProblemActionCode }

class function TAtlasHoverProblemActionCode.Encode(AProblem: Integer; AAction: TAtlasHoverProblemAction;
  AItem: Integer): Integer;
begin
  Result := (AProblem * cMaxRelated + AItem) * (Ord(High(TAtlasHoverProblemAction)) + 1) + Ord(AAction);
end;

class function TAtlasHoverProblemActionCode.Encode(AProblem: Integer; AAction: TAtlasHoverProblemAction): Integer;
begin
  Result := Encode(AProblem, AAction, 0);
end;

class procedure TAtlasHoverProblemActionCode.Decode(ACode: Integer; out AProblem: Integer;
  out AAction: TAtlasHoverProblemAction; out AItem: Integer);
var
  mRest: Integer;
begin
  AAction := TAtlasHoverProblemAction(ACode mod (Ord(High(TAtlasHoverProblemAction)) + 1));
  mRest := ACode div (Ord(High(TAtlasHoverProblemAction)) + 1);
  AProblem := mRest div cMaxRelated;
  AItem := mRest mod cMaxRelated;
end;

class procedure TAtlasHoverProblemActionCode.Decode(ACode: Integer; out AProblem: Integer;
  out AAction: TAtlasHoverProblemAction);
var
  mItem: Integer;
begin
  Decode(ACode, AProblem, AAction, mItem);
end;

{ TAtlasHoverView }

class function TAtlasHoverView.Create(const AData: TAtlasHoverData): TAtlasHoverView;
begin
  Result := Default(TAtlasHoverView);
  Result.Data := AData;
  Result.UsagesCount := -1;
  Result.Display := TAtlasDocDisplay.Create(TAtlasDocExpand.Last, 0);
end;

procedure TAtlasHoverView.Toggle(AToggle: TAtlasHoverPublishedToggle);
begin
  case AToggle of
    TAtlasHoverPublishedToggle.ShowInherited: HideInherited := not HideInherited;
    TAtlasHoverPublishedToggle.OnlyDefaults: OnlyDefaults := not OnlyDefaults;
    TAtlasHoverPublishedToggle.Properties: PropertiesCollapsed := not PropertiesCollapsed;
    TAtlasHoverPublishedToggle.Events: EventsCollapsed := not EventsCollapsed;
    TAtlasHoverPublishedToggle.MoreProperties: AllProperties := not AllProperties;
    TAtlasHoverPublishedToggle.MoreEvents: AllEvents := not AllEvents;
    TAtlasHoverPublishedToggle.TypeMembers: AllMembersView := not AllMembersView;
    TAtlasHoverPublishedToggle.TypeMethods: TypeMethodsOpen := not TypeMethodsOpen;
    TAtlasHoverPublishedToggle.MoreTypeMembers: AllTypeMembers := not AllTypeMembers;
  end;
end;

function TAtlasHoverView.TypeMembersShown: Boolean;
begin
  Result := Data.Facts.TypeMembers.Found and ((Length(Data.Members) = 0) or AllMembersView);
end;

function TAtlasHoverView.ExampleShown(AProblem: Integer): Boolean;
begin
  Result := (AProblem >= 0) and (AProblem <= High(Examples)) and (AProblem <= High(Problems)) and
    (Examples[AProblem].Id <> '');
end;

function TAtlasHoverView.CanCompare(AProblem: Integer): Boolean;
begin
  Result := (AProblem >= 0) and (AProblem <= High(Comparisons)) and (AProblem <= High(Problems)) and
    Comparisons[AProblem];
end;

function TAtlasHoverView.ProblemOrder: TArray<Integer>;
var
  mIndex, mCount: Integer;
begin
  // Fehler zuerst, die übrigen in ihrer Reihenfolge (stabil).
  Result := nil;
  SetLength(Result, Length(Problems));
  mCount := 0;
  for mIndex := 0 to High(Problems) do
  begin
    if Problems[mIndex].Severity = TAtlasProblemSeverity.Error then
    begin
      Result[mCount] := mIndex;
      Inc(mCount);
    end;
  end;
  for mIndex := 0 to High(Problems) do
  begin
    if Problems[mIndex].Severity <> TAtlasProblemSeverity.Error then
    begin
      Result[mCount] := mIndex;
      Inc(mCount);
    end;
  end;
end;

function TAtlasHoverView.Texts: TAtlasHoverTexts;
var
  mIndex: Integer;
begin
  Result := TAtlasHoverTexts.Current;
  Result.KindCaption := TAtlasHoverStrings.KindCaption(Data.Kind);
  if TAtlasHoverFalseAlarm.Offered then
  begin
    Result.ReportFalseAlarm := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverReportFalseAlarm);
  end;
  if TAtlasEditorSettings.CurrentRef.ProblemsFindingPath then
  begin
    Result.ShowPath := TAtlasHoverStrings.Text(TAtlasHoverTextId.HoverShowPath);
  end;
  SetLength(Result.Confidences, Length(Problems));
  // Hohe Konfidenz ist der Normalfall und bekommt keine eigene Zeile (#909).
  for mIndex := 0 to High(Problems) do
  begin
    if not SameText(Problems[mIndex].Confidence, 'high') then
    begin
      Result.Confidences[mIndex] := TAtlasStrings.Confidence(Problems[mIndex].Confidence);
    end;
  end;
end;

function TAtlasHoverView.SpokenText: string;
begin
  Result := Trim(Data.Declaration + '. ' + Copy(Data.Documentation, 1, cSpokenDocChars));
  if DebugValue.PlainText <> '' then
  begin
    Result := DebugValue.PlainText + '. ' + Result;
  end;
end;

function TAtlasHoverView.NeedsFullWidth: Boolean;
begin
  Result := (Data.Documentation <> '') or not Data.Doc.IsEmpty or (Length(Data.Ancestors) > 0);
  Result := Result or Data.Location.HasLocation or Pinned or (Length(Data.Members) > 0);
end;

end.
