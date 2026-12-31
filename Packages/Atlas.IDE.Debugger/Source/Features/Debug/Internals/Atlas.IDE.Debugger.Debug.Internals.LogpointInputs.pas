/// <summary>Gemerkte Eingaben der Logpunkte je Datei und Zeile, ohne IDE.</summary>
/// <remarks>
/// Logpunkte (#583): Der Haltepunkt der IDE trägt nur Meldung und Ausdruck; den Text mit Platzhaltern, „Zahl
/// aufzeichnen“ (#2552) und den Namen der Reihe merkt diese Unit, solange die IDE läuft. Dateien vergleichen wie
/// TPathKeys, Zeilen sind 0-basiert. Gefunden wird die Eingabe über Meldung und Ausdruck, nicht über die Zeile: Sie
/// kann sich nach dem Setzen verschoben haben.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.LogpointInputs;

interface

uses
  System.Generics.Collections,
  Atlas.IDE.Debugger.Debug.Contract.Logpoint;

type
  /// <summary>Setzt IAtlasLogpointInputs um.</summary>
  TAtlasLogpointInputs = class(TInterfacedObject, IAtlasLogpointInputs)
  private type
    /// <summary>Eingabe mit ihrer Stelle; FileKey nach TPathKeys.</summary>
    TEntry = record
      FileKey: string;
      Line: Integer;
      Input: TAtlasLogpointInput;
      /// <summary>Meldung und Ausdruck des Haltepunkts beim Setzen.</summary>
      Message: string;
      Expression: string;
    end;
  private
    FEntries: TDictionary<string, TEntry>;
    /// <summary>Schlüssel aus Datei und Zeile.</summary>
    class function KeyOf(const AFileName: string; ALine: Integer): string; static;
    /// <summary>Schlüssel des Eintrags zum Haltepunkt mit AMessage und AExpression; '' ohne.</summary>
    function KeyOfPlan(const AFileName, AMessage, AExpression: string): string;
  public
    /// <summary>Legt den leeren Speicher an.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Put(const AFileName: string; ALine: Integer; const AInput: TAtlasLogpointInput;
      const APlan: TAtlasLogpointPlan);
    /// <inheritdoc/>
    procedure Remove(const AFileName, AMessage, AExpression: string);
    /// <inheritdoc/>
    procedure Clear;
    /// <inheritdoc/>
    function TryGet(const AFileName, AMessage, AExpression: string; out AInput: TAtlasLogpointInput): Boolean;
    /// <inheritdoc/>
    function TryRecorded(const APlace: string; out AInput: TAtlasLogpointInput): Boolean;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Text.PathKeys,
  Atlas.IDE.Debugger.Debug.Internals.Logpoint;

{ TAtlasLogpointInputs }

constructor TAtlasLogpointInputs.Create;
begin
  inherited Create;
  FEntries := TDictionary<string, TEntry>.Create;
end;

destructor TAtlasLogpointInputs.Destroy;
begin
  FEntries.Free;
  inherited Destroy;
end;

class function TAtlasLogpointInputs.KeyOf(const AFileName: string; ALine: Integer): string;
begin
  Result := TPathKeys.KeyOf(AFileName) + '|' + IntToStr(ALine);
end;

function TAtlasLogpointInputs.KeyOfPlan(const AFileName, AMessage, AExpression: string): string;
var
  mFileKey: string;
  mPair: TPair<string, TEntry>;
begin
  Result := '';
  mFileKey := TPathKeys.KeyOf(AFileName);
  for mPair in FEntries do
  begin
    if (mPair.Value.FileKey = mFileKey) and (Trim(mPair.Value.Message) = Trim(AMessage)) and
      (Trim(mPair.Value.Expression) = Trim(AExpression)) then
    begin
      Exit(mPair.Key);
    end;
  end;
end;

procedure TAtlasLogpointInputs.Put(const AFileName: string; ALine: Integer; const AInput: TAtlasLogpointInput;
  const APlan: TAtlasLogpointPlan);
var
  mEntry: TEntry;
begin
  mEntry.FileKey := TPathKeys.KeyOf(AFileName);
  mEntry.Line := ALine;
  mEntry.Input := AInput;
  mEntry.Message := APlan.LogMessage;
  mEntry.Expression := APlan.EvalExpression;
  FEntries.AddOrSetValue(KeyOf(AFileName, ALine), mEntry);
end;

procedure TAtlasLogpointInputs.Remove(const AFileName, AMessage, AExpression: string);
begin
  FEntries.Remove(KeyOfPlan(AFileName, AMessage, AExpression));
end;

procedure TAtlasLogpointInputs.Clear;
begin
  FEntries.Clear;
end;

function TAtlasLogpointInputs.TryGet(const AFileName, AMessage, AExpression: string;
  out AInput: TAtlasLogpointInput): Boolean;
var
  mEntry: TEntry;
begin
  AInput := Default(TAtlasLogpointInput);
  Result := FEntries.TryGetValue(KeyOfPlan(AFileName, AMessage, AExpression), mEntry);
  if Result then
  begin
    AInput := mEntry.Input;
  end;
end;

function TAtlasLogpointInputs.TryRecorded(const APlace: string; out AInput: TAtlasLogpointInput): Boolean;
var
  mEntry: TEntry;
begin
  AInput := Default(TAtlasLogpointInput);
  if APlace = '' then
  begin
    Exit(False);
  end;
  for mEntry in FEntries.Values do
  begin
    if mEntry.Input.RecordValues and (mEntry.FileKey <> '') and
      TPathKeys.Same(TAtlasLogpoints.PlaceOf(mEntry.FileKey, mEntry.Line), APlace) then
    begin
      AInput := mEntry.Input;
      Exit(True);
    end;
  end;
  Result := False;
end;

end.
