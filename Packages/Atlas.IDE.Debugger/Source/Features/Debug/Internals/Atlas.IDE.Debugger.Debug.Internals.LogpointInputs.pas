/// <summary>Gemerkte Eingaben der Logpunkte je Datei und Zeile, ohne IDE.</summary>
/// <remarks>
/// Logpunkte (#583): Der Haltepunkt der IDE trägt nur Meldung und Ausdruck; den Text mit Platzhaltern, „Zahl
/// aufzeichnen“ (#2552) und den Namen der Reihe merkt diese Unit, solange die IDE läuft. Dateien vergleichen wie
/// TPathKeys, Zeilen sind 0-basiert.</remarks>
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
    end;
  private
    FEntries: TDictionary<string, TEntry>;
    /// <summary>Schlüssel aus Datei und Zeile.</summary>
    class function KeyOf(const AFileName: string; ALine: Integer): string; static;
  public
    /// <summary>Legt den leeren Speicher an.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Put(const AFileName: string; ALine: Integer; const AInput: TAtlasLogpointInput);
    /// <inheritdoc/>
    procedure Remove(const AFileName: string; ALine: Integer);
    /// <inheritdoc/>
    procedure Clear;
    /// <inheritdoc/>
    function TryGet(const AFileName: string; ALine: Integer; out AInput: TAtlasLogpointInput): Boolean;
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

procedure TAtlasLogpointInputs.Put(const AFileName: string; ALine: Integer; const AInput: TAtlasLogpointInput);
var
  mEntry: TEntry;
begin
  mEntry.FileKey := TPathKeys.KeyOf(AFileName);
  mEntry.Line := ALine;
  mEntry.Input := AInput;
  FEntries.AddOrSetValue(KeyOf(AFileName, ALine), mEntry);
end;

procedure TAtlasLogpointInputs.Remove(const AFileName: string; ALine: Integer);
begin
  FEntries.Remove(KeyOf(AFileName, ALine));
end;

procedure TAtlasLogpointInputs.Clear;
begin
  FEntries.Clear;
end;

function TAtlasLogpointInputs.TryGet(const AFileName: string; ALine: Integer; out AInput: TAtlasLogpointInput): Boolean;
var
  mEntry: TEntry;
begin
  AInput := Default(TAtlasLogpointInput);
  Result := FEntries.TryGetValue(KeyOf(AFileName, ALine), mEntry);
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
