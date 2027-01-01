/// <summary>Anfragen des Gliederungsfensters an den Server: Aufrufe je Methode und geerbte Mitglieder.</summary>
/// <remarks>
/// Aufrufe je Methode für die Ordnung „Aufrufe“ (#2580) und geerbte Mitglieder je Typ (#2581). Beide laufen im
/// Hintergrund; die Antwort kommt im Hauptthread unter der Sicherung der Gliederung an. Nach dem Freigeben verfällt,
/// was noch unterwegs ist. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Editor.Outline.Hosting.Requests;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Editor.Outline.Contract;

type
  /// <summary>Fragt den Server für das Gliederungsfenster; gehört seinem Dienst.</summary>
  TAtlasOutlineRequests = class(TAtlasAliveObject)
  private
    FRun: TAtlasOutlineRunCommand;
    /// <summary>ATake für eine Antwort: nur, solange das Objekt lebt.</summary>
    function Answer(const ATake: TProc<string>): TProc<string>;
  public
    /// <summary>ARun führt einen Serverbefehl im Hintergrund aus; nil: Der Server ist nicht zu fragen.</summary>
    constructor Create(const ARun: TAtlasOutlineRunCommand);
    /// <summary>Lässt sich der Server fragen?</summary>
    function Available: Boolean;
    /// <summary>Aufrufe je Methode der Datei AFileName; ATake bekommt die Antwort als JSON-Text.</summary>
    procedure UnitCalls(const AFileName: string; const ATake: TProc<string>);
    /// <summary>Geerbte Mitglieder des Typs ATypeName in AFileName; ATake bekommt die Antwort als JSON-Text.</summary>
    procedure InheritedMembers(const AFileName, ATypeName: string; const ATake: TProc<string>);
  end;

implementation

uses
  System.JSON,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Lsp.Session;

const
  cUnitCallsCommand = 'atlas.server.unitCalls';
  cUnitCallsTimeoutMs = 5000;
  cInheritedCommand = 'atlas.server.inheritedMembers';
  cInheritedTimeoutMs = 10000;

/// <summary>Argumente [uri] bzw. [uri, AExtra] als JSON-Text.</summary>
function CommandArguments(const AFileName, AExtra: string): string;
var
  mArguments: TJSONArray;
begin
  mArguments := TJSONArray.Create;
  try
    mArguments.Add(TLspSession.PathToUri(AFileName));
    if AExtra <> '' then
    begin
      mArguments.Add(AExtra);
    end;
    Result := mArguments.ToJSON;
  finally
    mArguments.Free;
  end;
end;

{ TAtlasOutlineRequests }

constructor TAtlasOutlineRequests.Create(const ARun: TAtlasOutlineRunCommand);
begin
  inherited Create;
  FRun := ARun;
end;

function TAtlasOutlineRequests.Available: Boolean;
begin
  Result := Assigned(FRun);
end;

function TAtlasOutlineRequests.Answer(const ATake: TProc<string>): TProc<string>;
var
  mAlive: IAtlasRequestAlive;
begin
  mAlive := Alive;
  Result :=
    procedure(AText: string)
    begin
      TAtlasGuard.Run(TAtlasFeature.Outline,
        procedure
        begin
          if mAlive.Alive then
          begin
            ATake(AText);
          end;
        end);
    end;
end;

procedure TAtlasOutlineRequests.UnitCalls(const AFileName: string; const ATake: TProc<string>);
begin
  FRun(cUnitCallsCommand, CommandArguments(AFileName, ''), cUnitCallsTimeoutMs, Answer(ATake));
end;

procedure TAtlasOutlineRequests.InheritedMembers(const AFileName, ATypeName: string; const ATake: TProc<string>);
begin
  FRun(cInheritedCommand, CommandArguments(AFileName, ATypeName), cInheritedTimeoutMs, Answer(ATake));
end;

end.
