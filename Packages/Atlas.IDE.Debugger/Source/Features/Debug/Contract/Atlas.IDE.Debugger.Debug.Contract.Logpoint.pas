/// <summary>Logpunkte als Datentypen, Verträge und Logik: Vorlage lesen, Haltepunkt planen, Meldungen
/// zusammenführen.</summary>
/// <remarks>
/// Logpunkte (#583) als Datentypen und Verträge für Logik und Hosting (#3093). Vorlage lesen, Haltepunkt planen und
/// Meldungen zusammenführen rechnet Atlas.IDE.Debugger.Debug.Internals.Logpoint; das Hosting erreicht das über
/// IAtlasLogpointLogic (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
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
