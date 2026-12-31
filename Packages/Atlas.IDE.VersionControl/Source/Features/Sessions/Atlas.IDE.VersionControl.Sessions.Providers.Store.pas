/// <summary>Ablage der Arbeitssitzungen je Branch auf der Platte: eine Datei je Projektgruppe und Branch.</summary>
/// <remarks>
/// Ablage der Arbeitssitzungen (#513) unter &lt;Datenordner&gt;\Sessions, außerhalb des Repositorys. Ort und Format
/// legt TAtlasBranchSessions fest. Eine unlesbare Datei zählt wie keine; die nächste Sitzung ersetzt sie. Schreibfehler
/// stehen einmal im Protokoll. Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.Sessions.Providers.Store;

interface

uses
  Atlas.IDE.VersionControl.Sessions.Contract;

type
  /// <summary>Ablage als JSON-Dateien.</summary>
  TAtlasBranchSessionStore = class(TInterfacedObject, IAtlasBranchSessionStore)
  private
    FDataRoot: string;
    /// <summary>Schreibt AText nach AFileName; False mit einer Zeile im Protokoll, wenn das scheitert.</summary>
    function TryWrite(const AFileName, AText: string): Boolean;
  public
    /// <summary>Ablage unter dem Datenordner ADataRoot.</summary>
    constructor Create(const ADataRoot: string);
    /// <inheritdoc/>
    function Load(const AProjectGroup, ABranch: string; out ASession: TAtlasBranchSession): Boolean;
    /// <inheritdoc/>
    function Save(const ASession: TAtlasBranchSession): Boolean;
    /// <inheritdoc/>
    function LastBranch(const AProjectGroup: string): string;
    /// <inheritdoc/>
    procedure Remember(const AProjectGroup, ABranch: string);
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Files.DataFile,
  Atlas.IDE.VersionControl.Sessions.Internals.Model;

const
  /// <summary>Name der Ablage im Protokoll.</summary>
  cProtocolName = 'Sitzungen je Branch'; // german-ok Protokoll

{ TAtlasBranchSessionStore }

constructor TAtlasBranchSessionStore.Create(const ADataRoot: string);
begin
  inherited Create;
  FDataRoot := ADataRoot;
end;

function TAtlasBranchSessionStore.Load(const AProjectGroup, ABranch: string;
  out ASession: TAtlasBranchSession): Boolean;
var
  mText: string;
begin
  ASession := Default(TAtlasBranchSession);
  Result := TAtlasDataFile.TryRead(TAtlasBranchSessions.FileFor(FDataRoot, AProjectGroup, ABranch), mText) and
    TAtlasBranchSessions.Parse(mText, AProjectGroup, ABranch, ASession);
end;

function TAtlasBranchSessionStore.Save(const ASession: TAtlasBranchSession): Boolean;
begin
  Result := TryWrite(TAtlasBranchSessions.FileFor(FDataRoot, ASession.ProjectGroup, ASession.Branch),
    TAtlasBranchSessions.ToJson(ASession));
end;

function TAtlasBranchSessionStore.LastBranch(const AProjectGroup: string): string;
var
  mText: string;
begin
  Result := '';
  if TAtlasDataFile.TryRead(TAtlasBranchSessions.LastBranchFileFor(FDataRoot, AProjectGroup), mText) then
  begin
    Result := TAtlasBranchSessions.ParseLastBranch(mText, AProjectGroup);
  end;
end;

procedure TAtlasBranchSessionStore.Remember(const AProjectGroup, ABranch: string);
begin
  // Scheitert das Schreiben, fällt nur ein Wechsel nicht auf, während die Projektgruppe geschlossen ist.
  TryWrite(TAtlasBranchSessions.LastBranchFileFor(FDataRoot, AProjectGroup),
    TAtlasBranchSessions.LastBranchJson(AProjectGroup, ABranch));
end;

function TAtlasBranchSessionStore.TryWrite(const AFileName, AText: string): Boolean;
begin
  Result := False;
  try
    TAtlasDataFile.Write(AFileName, AText);
    Result := True;
  except
    on E: Exception do
    begin
      TAtlasDataFile.ReportNotWritten(cProtocolName, E);
    end;
  end;
end;

end.
