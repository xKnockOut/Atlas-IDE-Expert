/// <summary>Logpunkte als Datentypen und Verträge für das Hosting: Vorlage, Haltepunkt, Eingaben, Meldungen.
/// </summary>
/// <remarks>
/// Logpunkte (#583) als Datentypen und Verträge für Logik und Hosting (#3093). Vorlage lesen, Haltepunkt planen und
/// Meldungen zusammenführen rechnet Atlas.IDE.Debugger.Debug.Internals.Logpoint, die Eingaben je Zeile merkt
/// Atlas.IDE.Debugger.Debug.Internals.LogpointInputs; das Hosting erreicht das über
/// IAtlasLogpointLogic (Atlas.IDE.Debugger.Debug.Hosting.BreakpointsLogic).</remarks>
unit Atlas.IDE.Debugger.Debug.Contract.Logpoint;

interface

uses
  System.SysUtils;

type
  {$SCOPEDENUMS ON}
  TAtlasLogpointPartKind = (Text, Expression);
  /// <summary>Fehler im Text: fehlende „}“, einzelne „}“, leerer Platzhalter.</summary>
  TAtlasLogpointError = (None, MissingClose, StrayClose, EmptyPlaceholder);
  {$SCOPEDENUMS OFF}

  TAtlasLogpointPart = record
    Kind: TAtlasLogpointPartKind;
    /// <summary>Text bzw. Ausdruck (getrimmt).</summary>
    Text: string;
    /// <summary>Formatangabe nach dem letzten „:“; '' ohne.</summary>
    Format: string;
  end;

  TAtlasLogpointTemplate = record
    Parts: TArray<TAtlasLogpointPart>;
    Error: TAtlasLogpointError;
    /// <summary>Stelle des Fehlers (ab 1); 0 ohne Fehler.</summary>
    ErrorPos: Integer;
    /// <summary>Ist die Vorlage gültig (alle Platzhalter geschlossen)?</summary>
    function Valid: Boolean;
    /// <summary>Ausdrücke der Platzhalter in der Reihenfolge der Vorlage.</summary>
    function Expressions: TArray<string>;
    /// <summary>Nur Text, keine Formatangabe, genau ein Platzhalter?</summary>
    function SingleRaw: Boolean;
  end;

  TAtlasLogpointPlan = record
  public const
    /// <summary>Stelle des Werts in der Meldung, wenn die IDE den Ausdruck auswertet.</summary>
    cValueMark = '{0}';
    /// <summary>Trenner vor dem Ort am Ende der Meldung.</summary>
    cPlaceMark = ' · ';
  public
    LogMessage: string;
    /// <summary>Von der IDE auszuwertender Ausdruck; '' ohne.</summary>
    EvalExpression: string;
    Condition: string;
    PassCount: Integer;
  end;

  /// <summary>Eingabe eines Logpunkts, wie der Dialog sie nimmt.</summary>
  TAtlasLogpointInput = record
    Text: string;
    Condition: string;
    PassCount: Integer;
    /// <summary>Werte als Zahlenreihe aufzeichnen (#2552).</summary>
    RecordValues: Boolean;
    /// <summary>Name der Reihe; '' = Text des Logpunkts.</summary>
    SeriesName: string;
  end;

  /// <summary>Gemerkte Eingaben der Logpunkte je Datei und Zeile (0-basiert), solange die IDE läuft.</summary>
  /// <remarks>Der Haltepunkt wandert beim Bearbeiten in andere Zeilen, die gemerkte Zeile nicht. Deshalb finden Remove
  /// und TryGet die Eingabe über Meldung und Ausdruck des Haltepunkts (die Meldung nennt den Ort beim Setzen).
  /// </remarks>
  IAtlasLogpointInputs = interface
    ['{3DCE7538-E626-443B-984A-CFCEC9CCB239}']
    /// <summary>Merkt AInput für AFileName, Zeile ALine, mit dem Haltepunkt APlan; ersetzt eine frühere Eingabe.
    /// </summary>
    procedure Put(const AFileName: string; ALine: Integer; const AInput: TAtlasLogpointInput;
      const APlan: TAtlasLogpointPlan);
    /// <summary>Vergisst die Eingabe des Haltepunkts in AFileName mit AMessage und AExpression.</summary>
    procedure Remove(const AFileName, AMessage, AExpression: string);
    /// <summary>Vergisst alle Eingaben.</summary>
    procedure Clear;
    /// <summary>Eingabe des Haltepunkts in AFileName mit AMessage und AExpression, gleich in welcher Zeile er jetzt
    /// steht; False ohne.</summary>
    function TryGet(const AFileName, AMessage, AExpression: string; out AInput: TAtlasLogpointInput): Boolean;
    /// <summary>Eingabe des Logpunkts am Ort APlace („Unit1.pas:12“, wie in der Ausgabe), wenn er Werte
    /// aufzeichnet (#2552); False sonst. Bei mehreren mit diesem Ort gilt der zuletzt gesetzte.</summary>
    function TryRecorded(const APlace: string; out AInput: TAtlasLogpointInput): Boolean;
  end;

  /// <summary>Führt Meldung und ausgewerteten Wert eines Logpunkts zu einer Zeile zusammen.</summary>
  IAtlasLogpointMerger = interface
    ['{2F7A9C41-6B0E-4D35-8E12-C4A6B9D3E057}']
    /// <summary>Haltepunkt-Zeile AText (ohne Präfix der IDE). True mit AOutput, wenn eine Logpunkt-Zeile fertig ist;
    /// False, wenn die Zeile wartet (Meldung mit „{0}“) oder kein Logpunkt ist (AIsLogpoint False).</summary>
    function Feed(const AText: string; out AOutput: string; out AIsLogpoint: Boolean): Boolean;
    /// <summary>Wartet eine Meldung auf ihren Wert?</summary>
    function Pending: Boolean;
    /// <summary>Präfix der Logpunkt-Meldungen.</summary>
    function Prefix: string;
  end;

  /// <summary>Logik der Logpunkte für das Hosting.</summary>
  IAtlasLogpointLogic = interface
    ['{1396062D-6198-4305-9282-E9B23C956222}']
    /// <summary>Text eines Logpunkts lesen.</summary>
    function Parse(AValue: string): TAtlasLogpointTemplate;
    /// <summary>Eigenschaften des Haltepunkts zu ATemplate; APlace z. B. "Unit1.pas:12".</summary>
    function Build(const ATemplate: TAtlasLogpointTemplate; const APrefix, APlace, ACondition: string;
      APassCount: Integer): TAtlasLogpointPlan;
    /// <summary>Ort für Meldung und Titel zu ALine (0-basiert): "Unit1.pas:12".</summary>
    function PlaceOf(const AFileName: string; ALine: Integer): string;
    /// <summary>Text der Vorlage aus Meldung und Ausdruck eines Haltepunkts, Gegenstück zu Build.</summary>
    function TemplateOf(const AMessage, AExpression, APrefix: string): string;
    /// <summary>Leerer Speicher für die Eingaben.</summary>
    function NewInputs: IAtlasLogpointInputs;
    /// <summary>Neues Zusammenführen für das Präfix.</summary>
    function NewMerger(AValue: string): IAtlasLogpointMerger;
  end;

implementation

{ TAtlasLogpointTemplate }

function TAtlasLogpointTemplate.Valid: Boolean;
begin
  Result := Error = TAtlasLogpointError.None;
end;

function TAtlasLogpointTemplate.Expressions: TArray<string>;
var
  mPart: TAtlasLogpointPart;
begin
  Result := nil;
  for mPart in Parts do
  begin
    if mPart.Kind = TAtlasLogpointPartKind.Expression then
    begin
      Result := Result + [mPart.Text];
    end;
  end;
end;

function TAtlasLogpointTemplate.SingleRaw: Boolean;
var
  mPart: TAtlasLogpointPart;
  mCount: Integer;
begin
  mCount := 0;
  Result := True;
  for mPart in Parts do
  begin
    if mPart.Kind = TAtlasLogpointPartKind.Expression then
    begin
      Inc(mCount);
      Result := Result and (mPart.Format = '');
    end;
  end;
  Result := Result and (mCount = 1);
end;

end.
