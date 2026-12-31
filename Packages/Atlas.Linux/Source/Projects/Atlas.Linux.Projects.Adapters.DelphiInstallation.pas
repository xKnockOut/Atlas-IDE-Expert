/// <summary>Delphi-Installationen unter Linux: keine; der Server indiziert dann nur das Projekt (Framework-Feature
/// Projects, #1109).</summary>
/// <remarks>
/// Framework-Feature "Projects" für Linux (#1109): Gegenstück zu
/// Atlas.Windows.Projects.Adapters.DelphiInstallation. Unter Linux gibt es kein RAD
/// Studio und keine Registry; Versions ist leer, Latest nil, und Create meldet
/// wie unter Windows für eine fehlende Version EProjectError. Der Server
/// indiziert dann nur das Projekt selbst (ohne RTL und VCL der Installation).</remarks>
unit Atlas.Linux.Projects.Adapters.DelphiInstallation;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Projects.Contract,
  Atlas.Text.TestSeam;

type
  TDelphiInstallation = class(TInterfacedObject, ILibraryPathProvider)
  private
    FVersion: string;
  public
    /// <summary>Installierte Delphi-Versionen: unter Linux keine.</summary>
    class function Versions: TArray<string>; static;
    /// <summary>Neueste Installation: unter Linux nil (für Tests).</summary>
    [TestSeam]
    class function Latest: ILibraryPathProvider; static;
    /// <summary>Löst EProjectError aus: Unter Linux ist keine Version installiert.</summary>
    constructor Create(const AVersion: string);
    { ILibraryPathProvider }
    /// <inheritdoc/>
    function LibraryPaths(const APlatform: string): TArray<string>;
    /// <inheritdoc/>
    function BrowsingPaths(const APlatform: string): TArray<string>;
    /// <inheritdoc/>
    function Variables: TArray<TPair<string, string>>;
    /// <summary>Verlangte Delphi-Version (BDS-Version wie „23.0“); unter Linux nie nutzbar, weil Create immer mit
    /// EProjectError endet.</summary>
    property Version: string read FVersion;
  end;

implementation

{ TDelphiInstallation }

constructor TDelphiInstallation.Create(const AVersion: string);
begin
  inherited Create;
  FVersion := AVersion;
  raise EProjectError.CreateFmt('Delphi-Version %s ist nicht installiert', [AVersion]);
end;

class function TDelphiInstallation.Versions: TArray<string>;
begin
  Result := nil;
end;

class function TDelphiInstallation.Latest: ILibraryPathProvider;
begin
  Result := nil;
end;

function TDelphiInstallation.LibraryPaths(const APlatform: string): TArray<string>;
begin
  Result := nil;
end;

function TDelphiInstallation.BrowsingPaths(const APlatform: string): TArray<string>;
begin
  Result := nil;
end;

function TDelphiInstallation.Variables: TArray<TPair<string, string>>;
begin
  Result := nil;
end;

end.
