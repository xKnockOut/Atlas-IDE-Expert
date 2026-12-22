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
  public
    /// <summary>Ablage unter dem Datenordner ADataRoot.</summary>
    constructor Create(const ADataRoot: string);
    /// <summary>Sitzung von AProjectGroup und ABranch; False, wenn keine lesbare vorliegt.</summary>
    function Load(const AProjectGroup, ABranch: string; out ASession: TAtlasBranchSession): Boolean;
    /// <summary>Schreibt ASession; False mit einer Zeile im Protokoll, wenn das scheitert.</summary>
    function Save(const ASession: TAtlasBranchSession): Boolean;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Plugin.Files.DataFile,
  Atlas.IDE.VersionControl.Sessions.Model;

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
  Result := False;
  try
    TAtlasDataFile.Write(TAtlasBranchSessions.FileFor(FDataRoot, ASession.ProjectGroup, ASession.Branch),
      TAtlasBranchSessions.ToJson(ASession));
    Result := True;
  except
    on E: Exception do
    begin
      TAtlasDataFile.ReportNotWritten(cProtocolName, E);
    end;
  end;
end;

end.
