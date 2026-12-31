/// <summary>Gemerkte Suche nach den Quelltexten eines Aufrufstapels, auch erfolglose.</summary>
/// <remarks>
/// Die Suche nach einer Datei liest die Dateilisten aller Projekte der Gruppe. Rahmen aus fremden Bibliotheken haben
/// dort keinen Quelltext und stehen in jedem Halt wieder im Stapel: Auch „nicht gefunden“ ('') wird deshalb gemerkt
/// (#4573). Groß-/Kleinschreibung des Dateinamens ist egal. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.SourceCache;

interface

uses
  System.Generics.Collections,
  Atlas.IDE.Debugger.Debug.Contract.CallStack;

type
  /// <summary>Setzt IAtlasDebugSourceCache um.</summary>
  TAtlasDebugSourceCache = class(TInterfacedObject, IAtlasDebugSourceCache)
  private
    /// <summary>Pfad ('' = nicht gefunden) je Schlüssel des Dateinamens.</summary>
    FPaths: TDictionary<string, string>;
  public
    /// <summary>Leerer Speicher.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <inheritdoc/>
    function TryGet(const AFileName: string; out APath: string): Boolean;
    /// <inheritdoc/>
    procedure Put(const AFileName, APath: string);
    /// <inheritdoc/>
    procedure Clear;
  end;

implementation

uses
  Atlas.Text.PathKeys;

{ TAtlasDebugSourceCache }

constructor TAtlasDebugSourceCache.Create;
begin
  inherited Create;
  FPaths := TDictionary<string, string>.Create;
end;

destructor TAtlasDebugSourceCache.Destroy;
begin
  FPaths.Free;
  inherited Destroy;
end;

function TAtlasDebugSourceCache.TryGet(const AFileName: string; out APath: string): Boolean;
begin
  APath := '';
  Result := FPaths.TryGetValue(TPathKeys.KeyOf(AFileName), APath);
end;

procedure TAtlasDebugSourceCache.Put(const AFileName, APath: string);
begin
  FPaths.AddOrSetValue(TPathKeys.KeyOf(AFileName), APath);
end;

procedure TAtlasDebugSourceCache.Clear;
begin
  FPaths.Clear;
end;

end.
