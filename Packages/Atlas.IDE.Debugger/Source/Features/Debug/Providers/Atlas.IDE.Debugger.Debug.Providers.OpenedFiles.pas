/// <summary>Logik der beim Debuggen geöffneten Dateien für das Hosting, umgesetzt mit den Internals des Features
/// (#3093).</summary>
unit Atlas.IDE.Debugger.Debug.Providers.OpenedFiles;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.OpenedFiles;

type
  /// <summary>Setzt IAtlasDebugOpenedFilesLogic um.</summary>
  TAtlasDebugOpenedFilesLogic = class(TInterfacedObject, IAtlasDebugOpenedFilesLogic)
  public
    /// <inheritdoc/>
    function NewOpenedFiles: IAtlasOpenedFiles;
    /// <inheritdoc/>
    function OpenedFilesModeOf(const AText: string): TAtlasCloseOpenedFiles;
    /// <inheritdoc/>
    function OpenedFilesNameOf(AMode: TAtlasCloseOpenedFiles): string;
    /// <inheritdoc/>
    function OpenedFileKeyOf(const AFileName: string): string;
  end;

implementation

uses
  Atlas.IDE.Debugger.Debug.Internals.OpenedFiles;

{ TAtlasDebugOpenedFilesLogic }

function TAtlasDebugOpenedFilesLogic.NewOpenedFiles: IAtlasOpenedFiles;
begin
  Result := TAtlasOpenedFiles.Create;
end;

function TAtlasDebugOpenedFilesLogic.OpenedFilesModeOf(const AText: string): TAtlasCloseOpenedFiles;
begin
  Result := TAtlasOpenedFiles.ModeOf(AText);
end;

function TAtlasDebugOpenedFilesLogic.OpenedFilesNameOf(AMode: TAtlasCloseOpenedFiles): string;
begin
  Result := TAtlasOpenedFiles.NameOf(AMode);
end;

function TAtlasDebugOpenedFilesLogic.OpenedFileKeyOf(const AFileName: string): string;
begin
  Result := TAtlasOpenedFiles.KeyOf(AFileName);
end;

end.
