/// <summary>Dateizugriff für atlas.server.leakSetup: geöffnete Dokumente vor der Platte.</summary>
/// <remarks>
/// Host-Adapter (#1880): setzt ILeakSetupFiles um; den Text liest ein Rückruf der Shell, der geöffnete Dokumente
/// kennt.</remarks>
unit Adapters.Lsp.LeakSetupFiles;

interface

uses
  Atlas.Common.Leaks.Contract;

type
  /// <summary>Liest AFileName; False, wenn die Datei fehlt.</summary>
  TLeakFilesReadText = reference to function(const AFileName: string; out AText: string): Boolean;

  /// <summary>Dateien für die Erkennung der Lecksuche.</summary>
  TLeakSetupFilesAdapter = class(TInterfacedObject, ILeakSetupFiles)
  private
    FReadText: TLeakFilesReadText;
  public
    /// <summary>AReadText liest Quelltexte, geöffnete Dokumente zuerst.</summary>
    constructor Create(const AReadText: TLeakFilesReadText);
    /// <inheritdoc/>
    function FileExists(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function ReadText(const AFileName: string; out AText: string): Boolean;
  end;

implementation

uses
  System.SysUtils;

{ TLeakSetupFilesAdapter }

constructor TLeakSetupFilesAdapter.Create(const AReadText: TLeakFilesReadText);
begin
  inherited Create;
  FReadText := AReadText;
end;

function TLeakSetupFilesAdapter.FileExists(const AFileName: string): Boolean;
begin
  Result := System.SysUtils.FileExists(AFileName);
end;

function TLeakSetupFilesAdapter.ReadText(const AFileName: string; out AText: string): Boolean;
begin
  Result := FReadText(AFileName, AText);
end;

end.
