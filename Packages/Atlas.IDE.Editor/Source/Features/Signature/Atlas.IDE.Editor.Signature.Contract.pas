/// <summary>Daten und Verträge des Parameter-Hints: Signaturen, Platzhalter, Quelle, Ansicht, Ablauf und
/// Entscheidungen.</summary>
/// <remarks>
/// Daten des Parameter-Hints (#436): Signaturen eines Aufrufs mit der Lage der
/// Parameter im Text, aktiver Signatur und aktivem Parameter, wie sie der
/// Server über textDocument/signatureHelp liefert (#32).
/// Platzhalter (#451): Bei Format und anderen Formatroutinen ordnet der Server
/// unter "format" jedem Platzhalter sein Argument in der Liste [...] zu, mit der
/// Lage im Dokument und einem erkannten Problem.
/// Erlaubte Werte (#2584): Ist der aktive Parameter eine Aufzählung, eine Menge darüber oder Boolean, liefert der
/// Server je Signatur in data.values die Werte; der Hint zeigt sie in einer Zeile, ein Klick setzt einen ein.</remarks>
unit Atlas.IDE.Editor.Signature.Contract;

interface

uses
  System.SysUtils,
  System.Types,
  System.Classes;

type
  TAtlasSignatureParameter = record
    /// <summary>Lage im Label der Signatur, 0-basiert, Stop exklusiv; -1 wenn unbekannt.</summary>
    Start: Integer;
    Stop: Integer;
    /// <summary>Doku des Parameters aus XMLDoc; '' ohne.</summary>
    Documentation: string;
    /// <summary>Text des Parameters im Label.</summary>
    function Text(const ALabel: string): string;
  end;

  /// <summary>Erlaubte Werte des aktiven Parameters (#2584, data.values der Signatur).</summary>
  TAtlasSignatureValues = record
    /// <summary>Werte wie im Quelltext (bei {$SCOPEDENUMS ON} mit Typpräfix), in Deklarationsreihenfolge.</summary>
    Values: TArray<string>;
    /// <summary>Zahl der Werte, die der Server nicht mehr geschickt hat.</summary>
    More: Integer;
    /// <summary>Parameter ist eine Menge: eingesetzt wird [Wert].</summary>
    IsSet: Boolean;
    /// <summary>Standardwert der Deklaration; '' ohne.</summary>
    DefaultValue: string;
    /// <summary>Aktiver Parameter der Antwort (0-basiert), für den die Werte gelten; -1 unbekannt.</summary>
    Parameter: Integer;
    /// <summary>Gibt es erlaubte Werte?</summary>
    function Found: Boolean;
  end;

  /// <summary>Ein Eintrag der Wertezeile (#2584): ein Wert oder „+n“ für den Rest.</summary>
  TAtlasSignatureValueChip = record
    Text: string;
    /// <summary>Einzusetzender Text (bei Mengen in [ ]); '' bei „+n“.</summary>
    Insert: string;
    IsDefault: Boolean;
  end;

  /// <summary>Breite eines Texts in der Schrift der Wertezeile.</summary>
  TAtlasSignatureTextWidth = reference to function(const AText: string): Integer;

  TAtlasSignature = record
    /// <summary>Ganze Signatur, z. B. "function Format(const Format: string; const Args: array of const):
    /// string".</summary>
    Label_: string;
    Documentation: string;
    Parameters: TArray<TAtlasSignatureParameter>;
    /// <summary>Ein bisheriges Argument passt nach seinem Typ nicht (#498, data.fits vom Server); False, wenn alle
    /// passen oder der Server nichts sagt.</summary>
    TypeMismatch: Boolean;
    /// <summary>Erlaubte Werte des aktiven Parameters (#2584).</summary>
    Values: TAtlasSignatureValues;
  end;

  /// <summary>Lage im Dokument: Zeile und Zeichen ab 0, Ende exklusiv.</summary>
  TAtlasFormatRange = record
    StartLine: Integer;
    StartCharacter: Integer;
    EndLine: Integer;
    EndCharacter: Integer;
    /// <summary>Leerer Bereich?</summary>
    function IsEmpty: Boolean;
  end;

  TAtlasFormatPlaceholder = record
    Text: string;
    /// <summary>Typbuchstabe klein (d u e f g n m p s x); #0 bei ungültigen Platzhaltern.</summary>
    TypeChar: Char;
    Valid: Boolean;
    /// <summary>Argumente ab 0, -1 = keins.</summary>
    Argument: Integer;
    WidthArgument: Integer;
    PrecisionArgument: Integer;
    /// <summary>Nur wenn der Formatstring als Literal im Aufruf steht.</summary>
    HasRange: Boolean;
    Range: TAtlasFormatRange;
  end;

  {$SCOPEDENUMS ON}
  TAtlasFormatProblem = (None, Invalid, TooManyArguments, TypeConflict);
  {$SCOPEDENUMS OFF}

  TAtlasSignatureFormat = record
    Found: Boolean;
    ListParameter: Integer;
    /// <summary>Höchstes verwendetes Argument + 1; -1 bei Index "*".</summary>
    ArgumentCount: Integer;
    /// <summary>Eintrag der Liste am Cursor, -1 außerhalb.</summary>
    ActiveArgument: Integer;
    Placeholders: TArray<TAtlasFormatPlaceholder>;
    /// <summary>Einträge der Liste, auch leere.</summary>
    Arguments: TArray<TAtlasFormatRange>;
    Problem: TAtlasFormatProblem;
    ProblemPlaceholder: Integer;
    ProblemArgument: Integer;
    /// <summary>Art des Literals beim Typkonflikt: string, char, integer, float, boolean.</summary>
    ProblemKind: string;
  end;

  TAtlasSignatureHelp = record
    Signatures: TArray<TAtlasSignature>;
    /// <summary>Vom Server gewählte Signatur bzw. -1.</summary>
    ActiveSignature: Integer;
    /// <summary>Vom Server ermittelter Parameter bzw. -1.</summary>
    ActiveParameter: Integer;
    /// <summary>Platzhalter einer Formatroutine (#451).</summary>
    Format: TAtlasSignatureFormat;
    /// <summary>Ohne Signaturen?</summary>
    function IsEmpty: Boolean;
  end;

  TAtlasSignatureCallback = reference to procedure(const AHelp: TAtlasSignatureHelp);

  /// <summary>Quelle des Parameter-Hints; die Kompositionswurzel setzt den Server-Anbieter ein.</summary>
  IAtlasSignatureSource = interface
    ['{9C248983-E271-4AC1-9F44-417B651EC5B4}']
    /// <summary>Fragt im Hintergrund; ACallback im Hauptthread. False, wenn nichts gestartet wurde.</summary>
    function Query(const AFileName, AText: string; ALine, ACharacter: Integer;
      const ACallback: TAtlasSignatureCallback): Boolean;
    /// <summary>Laufende Anfragen abbrechen, ohne zu warten; ihre Antworten verfallen.</summary>
    procedure Cancel;
    /// <summary>Bricht laufende Anfragen ab und wartet auf sie.</summary>
    procedure Shutdown;
  end;

  IAtlasSignatureView = interface
    ['{2A6C9E14-7B3D-4F58-9C21-E5D84B7A0F36}']
    /// <summary>Zeigt bzw. aktualisiert den Hint. AParameter kann über die Parameter der Signatur
    /// hinausgehen (dann ist keiner hervorgehoben).</summary>
    procedure ShowSignature(const AHelp: TAtlasSignatureHelp; ASignature, AParameter: Integer);
    /// <summary>Hint ausblenden.</summary>
    procedure HideSignature;
  end;

  TAtlasCallSite = record
    Found: Boolean;
    /// <summary>0-basierter Zeichenoffset der öffnenden Klammer im Text.</summary>
    OpenParen: Integer;
    /// <summary>0-basiert: Zahl der Kommas auf der Ebene des Aufrufs vor dem Caret.</summary>
    ActiveParameter: Integer;
    /// <summary>Name vor der Klammer (letzter Bezeichner, z. B. Create in TStringList.Create); '' nach ")" oder
    /// "]".</summary>
    Name: string;
    /// <summary>Namen der umschließenden Aufrufe, äußerster zuerst (#438).</summary>
    Outer: TArray<string>;
  end;

  {$SCOPEDENUMS ON}
  /// <summary>Taste im offenen Hint.</summary>
  TAtlasSignatureKey = (
    /// <summary>Nicht nehmen.</summary>
    None,
    /// <summary>Esc: schließen und für diesen Aufruf nicht wieder von selbst öffnen.</summary>
    Dismiss,
    /// <summary>Alt+↑: vorige Überladung.</summary>
    PreviousOverload,
    /// <summary>Alt+↓: nächste Überladung.</summary>
    NextOverload);

  /// <summary>Was nach einer Bewegung des Cursors mit dem offenen Hint geschieht.</summary>
  TAtlasSignatureStep = (
    /// <summary>Aufruf verlassen (auch durch „)“) oder in einen anderen gewechselt.</summary>
    Close,
    /// <summary>Inneren Aufruf nach vorn verlassen: den äußeren zeigen (#438).</summary>
    ShowOuter,
    /// <summary>Im selben Aufruf: Parameter nachziehen.</summary>
    Update);
  {$SCOPEDENUMS OFF}

  /// <summary>Zeile vor der letzten Änderung (Wieder öffnen nach entfernter „)“).</summary>
  TAtlasSignatureLastLine = record
    FileName: string;
    Line: Integer;
    Text: string;
  end;

  /// <summary>Mit Esc geschlossener Aufruf.</summary>
  TAtlasSignatureDismissed = record
    FileName: string;
    OpenParen: Integer;
  end;

  /// <summary>Stand der letzten Platzhalter-Anfrage (#451): Text, Cursor und Takte bis zur nächsten.</summary>
  TAtlasSignatureFormatState = record
    Text: string;
    Caret: Integer;
    Due: Integer;
  end;

  {$SCOPEDENUMS ON}
  TAtlasFormatLineKind = (None, Placeholder, Width, Precision, Unused, Problem);
  {$SCOPEDENUMS OFF}

  /// <summary>Inhalt der Hint-Zeile; die Texte baut die Oberfläche.</summary>
  TAtlasFormatLine = record
    Kind: TAtlasFormatLineKind;
    /// <summary>Platzhalter ab 0 und ihre Zahl.</summary>
    Placeholder: Integer;
    Count: Integer;
    /// <summary>Typbuchstabe des Platzhalters bzw. "*" für Breite und Genauigkeit.</summary>
    TypeChar: Char;
    PlaceholderText: string;
    /// <summary>Argument ab 0 (Unused, Problem).</summary>
    Argument: Integer;
    Problem: TAtlasFormatProblem;
    /// <summary>Art des Literals beim Typkonflikt.</summary>
    ProblemKind: string;
    /// <summary>Meldet die Zeile ein Problem oder einen unbenutzten Platzhalter?</summary>
    function IsError: Boolean;
  end;

  /// <summary>Eine einzufärbende Stelle in einer Zeile (Zeichen ab 0, Stop exklusiv).</summary>
  TAtlasFormatMark = record
    Line: Integer;
    Start: Integer;
    Stop: Integer;
    Slot: Integer;
  end;

  /// <summary>Breite des Bereichs AStart bis AStop (0-basiert, Stop exklusiv) eines eingefärbten Labels.</summary>
  TAtlasSignatureSpanWidth = reference to function(AStart, AStop: Integer): Integer;

  /// <summary>Name und Beschreibung des aktiven Parameters.</summary>
  TAtlasSignatureParameterDoc = record
    /// <summary>Gibt es den aktiven Parameter in der Überladung?</summary>
    Found: Boolean;
    /// <summary>Gibt es einen &lt;param&gt;-Text? Sonst steht in Text „nicht dokumentiert“.</summary>
    Documented: Boolean;
    /// <summary>Name ohne Modifizierer, Typ und Standardwert.</summary>
    Name: string;
    /// <summary>Beschreibung in einer Zeile.</summary>
    Text: string;
  end;

  /// <summary>Ablauf des offenen Hints (TAtlasSignatureController): Signaturen, aktiver Parameter, gezeigte
  /// Überladung.</summary>
  IAtlasSignatureController = interface
    ['{9295D627-0606-4145-AE59-3C47138A67DD}']
    /// <summary>Ist der Hint offen?</summary>
    function GetActive: Boolean;
    /// <summary>Signaturen des offenen Hints.</summary>
    function GetHelp: TAtlasSignatureHelp;
    /// <summary>Zeigt AHelp; AParameter ist der lokal gezählte aktive Parameter.</summary>
    procedure Show(const AHelp: TAtlasSignatureHelp; AParameter: Integer);
    /// <summary>Der aktive Parameter hat sich beim Tippen geändert.</summary>
    procedure UpdateParameter(AParameter: Integer);
    /// <summary>Neue Platzhalter-Zuordnung zum selben Aufruf (#451).</summary>
    procedure UpdateFormat(const AFormat: TAtlasSignatureFormat);
    /// <summary>Nächste Überladung zeigen, nach der letzten wieder die erste.</summary>
    procedure NextOverload;
    /// <summary>Vorige Überladung zeigen, vor der ersten die letzte.</summary>
    procedure PreviousOverload;
    /// <summary>Wählt die Überladung AIndex (Klick im Hint).</summary>
    procedure SelectOverload(AIndex: Integer);
    /// <summary>Hint schließen und die Signaturen vergessen.</summary>
    procedure Close;
    /// <summary>Ist der Hint offen?</summary>
    property Active: Boolean read GetActive;
    /// <summary>Signaturen des offenen Hints.</summary>
    property Help: TAtlasSignatureHelp read GetHelp;
  end;

  /// <summary>Entscheidungen des Parameter-Hints ohne Fenster für Editor und Hint (Hosting): Aufruf am Cursor,
  /// Tasten, Schritte, Platzhalter-Zeile und -Farben, passende Überladungen, Texte und Maße. Die
  /// Komposition setzt die Umsetzung aus Atlas.IDE.Editor.Signature.Providers.Rules ein.</summary>
  IAtlasSignatureRules = interface
    ['{E857D9EF-9CEE-4504-9F74-9CDCAC3A0EAD}']
    /// <summary>Innerster offener Aufruf vor ACaret (0-basierter Zeichenoffset in AText).</summary>
    function Scan(const AText: string; ACaret: Integer): TAtlasCallSite;
    /// <summary>Taste AKey mit AShift bei offenem Hint (AActive) mit ACount Überladungen.</summary>
    function Key(AKey: Word; AShift: TShiftState; AActive: Boolean; ACount: Integer): TAtlasSignatureKey;
    /// <summary>Schritt für den Aufruf ASite am Cursor, wenn der Hint an der Klammer AOpenParen hängt.</summary>
    function Step(const ASite: TAtlasCallSite; AOpenParen: Integer): TAtlasSignatureStep;
    /// <summary>Gilt die Antwort des Servers noch? Der Cursor steht im selben Aufruf (Klammer AOpenParen).</summary>
    function StillAtCall(const ASite: TAtlasCallSite; AOpenParen: Integer): Boolean;
    /// <summary>Im Detailpanel gewählte Überladung übernehmen (#425)?</summary>
    function TakesOverload(const APreferredName, AName: string; AIndex, ACount: Integer): Boolean;
    /// <summary>Nach einer entfernten „)“ wieder öffnen, nicht für den mit Esc geschlossenen Aufruf?</summary>
    function Reopens(const ASite: TAtlasCallSite; const ADismissed: TAtlasSignatureDismissed;
      const AFileName: string): Boolean;
    /// <summary>Hat die Änderung bei geschlossenem Hint genau eine „)“ entfernt?</summary>
    function RemovedParen(const ALast: TAtlasSignatureLastLine; const AFileName: string; ALine: Integer;
      const ALineText: string; AActive: Boolean): Boolean;
    /// <summary>Nächster Takt für die Platzhalter (#451): True, wenn nach Ruhe jetzt neu angefragt wird.</summary>
    function FormatDue(var AState: TAtlasSignatureFormatState; const AText: string; ACaret: Integer): Boolean;
    /// <summary>Text von der öffnenden Klammer bis zum Cursor in derselben Zeile; sonst ''.</summary>
    function ParenRun(const AText: string; ACaret, AOpenParen, ACharacter: Integer): string;
    /// <summary>Verschiebung des Hints in Pixeln beim Scrollen.</summary>
    function ScrollShift(AOpenedTop, ANowTop, ARowHeight: Integer): Integer;
    /// <summary>Platzhalter-Zeile zum Eintrag AArgument (-1 außerhalb der Liste: nur ein Problem, #451).</summary>
    function FormatLine(const AFormat: TAtlasSignatureFormat; AArgument: Integer): TAtlasFormatLine;
    /// <summary>Alle einzufärbenden Stellen, nach Zeile und Anfang sortiert (#451).</summary>
    function FormatMarks(const AFormat: TAtlasSignatureFormat): TArray<TAtlasFormatMark>;
    /// <summary>Reicht ASignature für so viele Argumente (AParameter 0-basiert)?</summary>
    function CountFits(const ASignature: TAtlasSignature; AParameter: Integer): Boolean;
    /// <summary>Keine Überladung erlaubt so viele Argumente (#439).</summary>
    function TooManyArguments(const AHelp: TAtlasSignatureHelp; AParameter: Integer): Boolean;
    /// <summary>Wertezeile (#2584) für AParameter: Werte in Deklarationsreihenfolge, die zusammen mit
    /// ASeparatorWidth je Trenner in AAvailable passen, der Rest als „+n“; leer, wenn die Werte nicht zu AParameter
    /// gehören.</summary>
    function ValueChips(const AValues: TAtlasSignatureValues; AParameter, AAvailable, ASeparatorWidth: Integer;
      const AWidth: TAtlasSignatureTextWidth): TArray<TAtlasSignatureValueChip>;
    /// <summary>Name und Beschreibung des Parameters AParameter der Überladung ASignature, mit „optional,
    /// Standard …“ bei einem Standardwert (#441); Found = False ohne einen solchen Parameter.</summary>
    function ParameterDoc(const AHelp: TAtlasSignatureHelp; ASignature, AParameter: Integer):
      TAtlasSignatureParameterDoc;
    /// <summary>Beschreibung der Überladung ASignature in einer Zeile (nur der erste Absatz); '' ohne.</summary>
    function Summary(const AHelp: TAtlasSignatureHelp; ASignature: Integer): string;
    /// <summary>Teile der Pfadzeile (#438): höchstens drei Ebenen samt dem gezeigten Aufruf, darüber „…“.</summary>
    function CrumbParts(const AOuter: TArray<string>; const ACallName: string): TArray<string>;
    /// <summary>Zeilen des Labels ALabel als Bereiche (0-basiert, Stop exklusiv), umbrochen hinter „; “ auf
    /// AAvailable; Folgezeilen sind um AIndent schmaler.</summary>
    function LabelLines(const ALabel: string; AAvailable, AIndent: Integer;
      const AWidth: TAtlasSignatureSpanWidth): TArray<TPoint>;
    /// <summary>Lage des Hints: unter (bzw. mit AAbove über) der Zeile AAnchor, passt er dort nicht in AArea, auf
    /// der anderen Seite; rechts nicht über den Rand.</summary>
    function PopupBounds(const AAnchor, AArea: TRect; AAbove: Boolean; AWidth, AHeight: Integer): TRect;
    /// <summary>Text der Sprachausgabe: Überladung ASignature, aktiver Parameter und, wenn nicht leer,
    /// Platzhalter-Zeile APlaceholder und Wertezeile AValues.</summary>
    function Spoken(const AHelp: TAtlasSignatureHelp; ASignature, AParameter: Integer; const APlaceholder,
      AValues: string): string;
    /// <summary>Neuer Ablauf für die Ansicht AView.</summary>
    function NewController(const AView: IAtlasSignatureView): IAtlasSignatureController;
  end;

implementation

{ TAtlasSignatureParameter }

function TAtlasSignatureParameter.Text(const ALabel: string): string;
begin
  if (Start >= 0) and (Stop > Start) then
  begin
    Result := Copy(ALabel, Start + 1, Stop - Start);
  end
  else
  begin
    Result := '';
  end;
end;

{ TAtlasSignatureValues }

function TAtlasSignatureValues.Found: Boolean;
begin
  Result := Length(Values) > 0;
end;

{ TAtlasFormatRange }

function TAtlasFormatRange.IsEmpty: Boolean;
begin
  Result := (StartLine = EndLine) and (StartCharacter >= EndCharacter);
end;

{ TAtlasSignatureHelp }

function TAtlasSignatureHelp.IsEmpty: Boolean;
begin
  Result := Length(Signatures) = 0;
end;

{ TAtlasFormatLine }

function TAtlasFormatLine.IsError: Boolean;
begin
  Result := Kind in [TAtlasFormatLineKind.Problem, TAtlasFormatLineKind.Unused];
end;

end.
