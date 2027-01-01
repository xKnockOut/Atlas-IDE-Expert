/// <summary>Dateien neben einer Unit für die Prüfregeln (IRuleFolderFiles).</summary>
unit Rules.Providers.FolderFiles;

interface

uses
  Rules.Contract.CheckContext,
  Rules.Contract.Checks;

type
  /// <summary>IRuleFolderFiles über die Dateien auf der Platte.</summary>
  TRuleFolderFilesProvider = class(TInterfacedObject, IRuleFolderFiles)
  public
    /// <inheritdoc/>
    function OnDisk(const AFileName: string): string;
    /// <inheritdoc/>
    procedure Attach(var AContext: TRuleCheckContext);
  end;

implementation

uses
  System.SysUtils,
  Rules.Internals.FolderFiles;

{ TRuleFolderFilesProvider }

function TRuleFolderFilesProvider.OnDisk(const AFileName: string): string;
begin
  Result := TRuleFolderFiles.OnDisk(AFileName);
end;

procedure TRuleFolderFilesProvider.Attach(var AContext: TRuleCheckContext);
var
  mFolder: string;
begin
  mFolder := ExtractFilePath(AContext.FileName);
  AContext.ReadFile := TRuleFolderFiles.Reader(mFolder);
  AContext.FileExists := TRuleFolderFiles.Exists(mFolder);
  AContext.FolderExists := TRuleFolderFiles.FolderExists(mFolder);
  AContext.ListUnits := TRuleFolderFiles.ListUnits(mFolder);
end;

end.
