/// <summary>Vertrag der Marke „Wer gibt das frei?“: Stellen der Antwort, Texte, Stand des Abrufs und Logik der
/// Marke.</summary>
/// <remarks>
/// Vertrag der Marke „Wer gibt das frei?“ (#1877): Stellen der Antwort von atlas.server.ownership, Texte, Stand des
/// Abrufs und IAtlasOwnershipLogic, über die die Marke im Editor (Atlas.IDE.Rules.Ownership.Hosting.Hints) Lesen,
/// Ton, Texte und Entscheidungen (Atlas.IDE.Rules.Ownership.Marks, .Plan) erreicht.</remarks>
unit Atlas.IDE.Rules.Ownership.Contract;

interface

uses
  System.SysUtils;

const
  /// <summary>Befehl des Servers, der die Stellen einer Datei liefert.</summary>
  cAtlasOwnershipCommand = 'atlas.server.ownership';

type
{$SCOPEDENUMS ON}
  /// <summary>Art der Freigabe wie TOwnershipSites.cKindNames des Servers.</summary>
  TAtlasOwnershipKind = (InDestroy, InFinally, Freed, Owner, OwnedList, RefCounted, Returned, Passed, Unknown, Never,
    FreedBy, TakenBy, Lent);
  /// <summary>Farbe der Marke: grün, gelb, rot.</summary>
  TAtlasOwnershipTone = (Safe, Elsewhere, Never);
  /// <summary>Behälter-Hinweis wie TOwnershipSites.cContainerNames.</summary>
  TAtlasOwnershipContainer = (None, OwnsElements, ElementsOwned);
{$SCOPEDENUMS OFF}

  /// <summary>Eine Erzeugung T.Create(…) aus der Antwort; Zeilen ab 0.</summary>
  TAtlasOwnershipMark = record
    Line: Integer;
    Character: Integer;
    /// <summary>Zeile der Erzeugung beim Abruf, ohne Leerraum am Ende.</summary>
    LineText: string;
    ClassName: string;
    Target: string;
    Kind: TAtlasOwnershipKind;
    /// <summary>Zeile der Freigabe; -1 ohne.</summary>
    FreeLine: Integer;
    Detail: string;
    Container: TAtlasOwnershipContainer;
    ContainerOwner: string;
    Rule: string;
    Message: string;
    /// <summary>Ton der Stelle nach ihrer Art: grün (sicher), gelb (anderswo) oder rot (nie).</summary>
    function Tone: TAtlasOwnershipTone;
  end;

  /// <summary>Texte der Marken und Tooltips in der Sprache der IDE
  /// (aus Atlas.IDE.Rules.Ownership.Hosting.Texts).</summary>
  TAtlasOwnershipTexts = record
    /// <summary>Beschriftung je Art; InDestroy, InFinally und Freed mit %d (Zeile), Owner, OwnedList, Passed,
    /// FreedBy, TakenBy und Lent mit %s.</summary>
    Labels: array[TAtlasOwnershipKind] of string;
    /// <summary>Freed mit Methode: %s, %d.</summary>
    FreedIn: string;
    /// <summary>Passed ohne Empfänger.</summary>
    PassedSomewhere: string;
    /// <summary>Erklärung je Art im Tooltip; Never mit %s (Regel).</summary>
    Reasons: array[TAtlasOwnershipKind] of string;
    /// <summary>Anhang der Beschriftung je Behälter; ElementsOwned mit %s.</summary>
    ContainerLabels: array[TAtlasOwnershipContainer] of string;
    /// <summary>Erklärung je Behälter im Tooltip; ElementsOwned mit %s.</summary>
    ContainerReasons: array[TAtlasOwnershipContainer] of string;
    /// <summary>Überschrift des Tooltips mit %s (Ziel bzw. Klasse).</summary>
    Title: string;
    /// <summary>Hinweis auf den Klick mit %d (Zeile).</summary>
    Jump: string;
  end;

  /// <summary>Zuletzt gefragter Stand: Datei und Zeit der Prüfung, nach der gefragt wurde.</summary>
  TAtlasOwnershipFetch = record
    FileName: string;
    CheckAt: TDateTime;
    /// <summary>Neu fragen? Andere Datei als AFileName, oder ACheckFile ist AFileName und seit dem letzten Abruf
    /// neu geprüft (ACheckAt).</summary>
    function Due(const AFileName, ACheckFile: string; ACheckAt: TDateTime): Boolean;
    /// <summary>Abruf für AFileName nach der Prüfung ACheckAt gestellt.</summary>
    procedure Asked(const AFileName, ACheckFile: string; ACheckAt: TDateTime);
    /// <summary>Stand verwerfen: keine Datei, keine Prüfung.</summary>
    procedure Reset;
  end;

{$SCOPEDENUMS ON}
  /// <summary>Was der Tooltip beim Takt tut.</summary>
  TAtlasOwnershipTipStep = (
    /// <summary>Nichts (Wartezeit läuft oder schon sichtbar).</summary>
    Stay,
    /// <summary>Maus nicht mehr über Marke oder Tooltip: schließen.</summary>
    Close,
    /// <summary>Lange genug überfahren: zeigen.</summary>
    Show);

{$SCOPEDENUMS OFF}

  /// <summary>Logik der Marke für die Oberfläche (Atlas.IDE.Rules.Ownership.Marks und .Plan).</summary>
  IAtlasOwnershipLogic = interface
    ['{2B8E5C71-9A4D-4F36-8E1B-7C3D5A9F0E62}']
    /// <summary>Argumente des Befehls cAtlasOwnershipCommand für die Datei mit der URI AUri.</summary>
    function Arguments(const AUri: string): string;
    /// <summary>Stellen der Antwort AJson; nil bei leerer oder unlesbarer Antwort.</summary>
    function Parse(const AJson: string): TArray<TAtlasOwnershipMark>;
    /// <summary>Stellen nach editor.ownershipHints.onlyProblems: ohne grüne, wenn AOnlyProblems.</summary>
    function Visible(const AMarks: TArray<TAtlasOwnershipMark>; AOnlyProblems: Boolean): TArray<TAtlasOwnershipMark>;
    /// <summary>Stellen der Zeile ALine (ab 0), deren Zeilentext noch ALineText ist (ohne Leerraum am Ende).</summary>
    function AtLine(const AMarks: TArray<TAtlasOwnershipMark>; ALine: Integer;
      const ALineText: string): TArray<TAtlasOwnershipMark>;
    /// <summary>Beschriftung der Stellen einer Zeile, mehrere mit „ | “ getrennt.</summary>
    function LineCaption(const AMarks: TArray<TAtlasOwnershipMark>; const ATexts: TAtlasOwnershipTexts): string;
    /// <summary>Kräftigster Ton der Stellen: rot vor gelb vor grün.</summary>
    function LineTone(const AMarks: TArray<TAtlasOwnershipMark>): TAtlasOwnershipTone;
    /// <summary>Zeile der ersten Freigabe (ab 0); -1 ohne.</summary>
    function JumpLine(const AMarks: TArray<TAtlasOwnershipMark>): Integer;
    /// <summary>Überschrift des Tooltips (Ziel der ersten Stelle, sonst ihre Klasse).</summary>
    function TipTitle(const AMarks: TArray<TAtlasOwnershipMark>; const ATexts: TAtlasOwnershipTexts): string;
    /// <summary>Text des Tooltips: je Stelle Beschriftung, Weg dorthin, Behälter, Meldung der Regel; am Ende der
    /// Klick.</summary>
    function TipText(const AMarks: TArray<TAtlasOwnershipMark>; const ATexts: TAtlasOwnershipTexts): string;
    /// <summary>Laufen die Marken? Atlas an (AEnabled), editor.ownershipHints an, Prüfung nicht abgeschaltet.</summary>
    function Wanted(AEnabled, AHints, ADisabled: Boolean): Boolean;
    /// <summary>Bekommt AFileName Marken (.pas, .dpr)?</summary>
    function MarksFile(const AFileName: string): Boolean;
    /// <summary>Springt der Klick? Linke Taste ohne Umschalt, Alt und Strg, Marken gezeichnet, eingeschaltet.</summary>
    function ClickJumps(ALeftButton, AModifier, AHasHits, AWanted: Boolean): Boolean;
    /// <summary>Verfallen die gemerkten Marken (erste mit oberster Zeile AFirstTopRow), weil die neue bei ATopRow
    /// gezeichnet wurde?</summary>
    function ForgetsHits(AHasHits: Boolean; AFirstTopRow, ATopRow: Integer): Boolean;
    /// <summary>Index der gemerkten Marke derselben Zeile ALine unter ALines; -1 ohne.</summary>
    function SameLine(const ALines: TArray<Integer>; ALine: Integer): Integer;
    /// <summary>Nächster Schritt des Tooltips: Maus über Marke oder Tooltip (AInside), Tooltip sichtbar, überfahren
    /// seit ASince, Verzögerung ADelayMs.</summary>
    function TipStep(AInside, ATipShown: Boolean; ASince, ANowMs, ADelayMs: UInt64): TAtlasOwnershipTipStep;
  end;

implementation

{ TAtlasOwnershipMark }

function TAtlasOwnershipMark.Tone: TAtlasOwnershipTone;
begin
  case Kind of
    TAtlasOwnershipKind.InDestroy, TAtlasOwnershipKind.InFinally, TAtlasOwnershipKind.Owner,
    TAtlasOwnershipKind.OwnedList, TAtlasOwnershipKind.RefCounted:
      Result := TAtlasOwnershipTone.Safe;
    TAtlasOwnershipKind.Never:
      Result := TAtlasOwnershipTone.Never;
  else
    Result := TAtlasOwnershipTone.Elsewhere;
  end;
end;

{ TAtlasOwnershipFetch }

function TAtlasOwnershipFetch.Due(const AFileName, ACheckFile: string; ACheckAt: TDateTime): Boolean;
begin
  Result := (AFileName <> '') and (not SameText(FileName, AFileName) or
    (SameText(ACheckFile, AFileName) and (ACheckAt > CheckAt)));
end;

procedure TAtlasOwnershipFetch.Asked(const AFileName, ACheckFile: string; ACheckAt: TDateTime);
begin
  FileName := AFileName;
  CheckAt := 0;
  if SameText(ACheckFile, AFileName) then
  begin
    CheckAt := ACheckAt;
  end;
end;

procedure TAtlasOwnershipFetch.Reset;
begin
  FileName := '';
  CheckAt := 0;
end;

end.
