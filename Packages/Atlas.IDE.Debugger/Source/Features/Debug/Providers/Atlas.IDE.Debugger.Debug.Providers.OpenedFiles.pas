/// <summary>Logik der beim Debuggen geöffneten Dateien für das Hosting: setzt die Logik aus der Root und nimmt sie beim
/// Abmelden zurück.</summary>
/// <remarks>
/// Logik des Bereichs OpenedFiles für das Hosting (#3093): füllt TAtlasDebugOpenedFilesLogic aus Root und legt sie in
/// TAtlasDebugOpenedFilesSlot ab (Atlas.IDE.Debugger.Debug.Hosting.Logic).</remarks>
unit Atlas.IDE.Debugger.Debug.Providers.OpenedFiles;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.OpenedFiles;

/// <summary>Logik aus Root.</summary>
function OpenedFilesLogic: TAtlasDebugOpenedFilesLogic;
/// <summary>Logik für das Hosting setzen.</summary>
procedure UseOpenedFilesLogic;
/// <summary>Logik zurücknehmen.</summary>
procedure ReleaseOpenedFilesLogic;

implementation

uses
  Atlas.IDE.Debugger.Debug.Hosting.StopsLogic,
  Atlas.IDE.Debugger.Debug.Internals.OpenedFiles;

function OpenedFilesLogic: TAtlasDebugOpenedFilesLogic;
begin
  Result.NewOpenedFiles :=
    function: IAtlasOpenedFiles
    begin
      Result := TAtlasOpenedFiles.Create;
    end;
  Result.OpenedFilesModeOf :=
    function(const AText: string): TAtlasCloseOpenedFiles
    begin
      Result := TAtlasOpenedFiles.ModeOf(AText);
    end;
  Result.OpenedFilesNameOf :=
    function(AMode: TAtlasCloseOpenedFiles): string
    begin
      Result := TAtlasOpenedFiles.NameOf(AMode);
    end;
  Result.OpenedFileKeyOf :=
    function(const AFileName: string): string
    begin
      Result := TAtlasOpenedFiles.KeyOf(AFileName);
    end;
end;

procedure UseOpenedFilesLogic;
begin
  TAtlasDebugOpenedFilesSlot.Use(OpenedFilesLogic);
end;

procedure ReleaseOpenedFilesLogic;
begin
  TAtlasDebugOpenedFilesSlot.Release;
end;

end.
