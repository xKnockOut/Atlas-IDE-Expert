/// <summary>Papierkorb von Windows für .dcu-Dateien.</summary>
/// <remarks>
/// Prüfung auf veraltete, doppelte und fremde .dcu-Dateien (#552), Aufräumen: verschiebt eine .dcu in den Papierkorb
/// (mit Rückgängig im Explorer), nie eine andere Datei und nie eine unter dem Installationsordner von RAD Studio. Ein
/// Fehler steht nur im Protokoll.</remarks>
unit Atlas.IDE.Build.DcuCheck.Providers.RecycleBin;

interface

uses
  Atlas.IDE.Build.DcuCheck.Contract;

type
  TAtlasDcuRecycleBin = class(TInterfacedObject, IAtlasDcuRecycleBin)
  public
    /// <inheritdoc/>
    function Recycle(const AFile, AInstallFolder: string): Boolean;
  end;

implementation

uses
  Winapi.Windows,
  Winapi.ShellAPI,
  System.SysUtils,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Guard;

const
  cDcuExt = '.dcu';

{ TAtlasDcuRecycleBin }

function TAtlasDcuRecycleBin.Recycle(const AFile, AInstallFolder: string): Boolean;
var
  mOperation: TSHFileOpStruct;
  mFrom: string;
begin
  Result := False;
  if not SameText(ExtractFileExt(AFile), cDcuExt) or TPathKeys.IsInside(AFile, AInstallFolder) then
  begin
    Exit;
  end;
  try
    // Doppelt nullterminiert, wie SHFileOperation es verlangt.
    mFrom := AFile + #0#0;
    FillChar(mOperation, SizeOf(mOperation), 0);
    mOperation.wFunc := FO_DELETE;
    mOperation.pFrom := PChar(mFrom);
    mOperation.fFlags := FOF_ALLOWUNDO or FOF_NOCONFIRMATION or FOF_SILENT or FOF_NOERRORUI;
    Result := (SHFileOperation(mOperation) = 0) and not mOperation.fAnyOperationsAborted;
  except
    on E: Exception do
    begin
      TAtlasGuard.Report(TAtlasFeature.Build, E);
    end;
  end;
end;

end.
