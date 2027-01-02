/// <summary>Namensindex der Bibliothek (#4020) eines Arbeitsbereichs: Symbole, Cache-Datei und Stand.</summary>
/// <remarks>
/// Host-Rolle Core: Aus Projekt und Einstellungen folgt, ob ein Arbeitsbereich den Namensindex braucht, mit welchen
/// Symbolen er gelesen wird und in welcher Cache-Datei er liegt. Den Stand für get_index_coverage liest StageOf aus der
/// Kopfzeile dieser Datei: Der MCP-Server baut keinen eigenen Namensindex auf, er sieht den des Editors.</remarks>
unit Core.LibraryNames;

interface

uses
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Index.Contract,
  Atlas.Common.Projects.Contract.UnitLookup,
  Core.Workspace;

type
  /// <summary>Wertet den Arbeitsbereich für den Namensindex der Bibliothek aus; ohne eigenen Zustand.</summary>
  TCoreLibraryNames = class
  public
    /// <summary>Off oder Covered, wenn ASettings keinen Namensindex braucht, sonst Pending.</summary>
    class function StateOf(const ASettings: TServerSettings): TLibraryNameState; static;
    /// <summary>Symbole der Bibliothek nach Plattform und Delphi-Version des Projekts von AWorkspace; nil, solange es
    /// nicht geladen ist.</summary>
    class function DefinesOf(AWorkspace: TCoreWorkspace): TArray<string>; static;
    /// <summary>Cache-Datei von AWorkspace zu den Symbolen ADefines.</summary>
    class function CacheFileOf(AWorkspace: TCoreWorkspace; const ADefines: TArray<string>): string; static;
    /// <summary>Stand für den Bericht; die Zahlen aus der Kopfzeile von ACacheFile, ohne sie Pending.</summary>
    class function StageFrom(const ASettings: TServerSettings; const ACacheFile: string): TLibraryNameStage; static;
    /// <summary>Stand des Arbeitsbereichs AWorkspace für den Bericht.</summary>
    class function StageOf(AWorkspace: TCoreWorkspace): TLibraryNameStage; static;
    /// <summary>Findet der Compiler über ALookup eine Unit, die AFileName (absolut) einbindet (#4338)? Nur ein
    /// sicheres Nein ergibt False. Nil ohne ALookup und solange der Katalog der Unit-Dateien nicht gelesen ist: Dann
    /// hielte das erste Lesen der Ordner die Anfrage auf.</summary>
    class function UsableFunc(const ALookup: IUnitLookup; const AFileName: string): TUnitUsableFunc; static;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Atlas.Common.Index.LibraryNameCache,
  Atlas.Common.Index.ProjectFiles,
  Atlas.Common.Projects.Contract;

const
  /// <summary>So viele Bytes reichen für die Kopfzeile der Cache-Datei.</summary>
  cHeadBytes = 256;
  /// <summary>Zeilenende der Kopfzeile.</summary>
  cLineEnd = 10;

/// <summary>Erste Zeile von AFileName; '' ohne Datei und wenn sie nicht lesbar ist. Liest nur den Anfang.</summary>
function FirstLineOf(const AFileName: string): string;
var
  mStream: TFileStream;
  mBytes: TBytes;
  mCount, mEnd: Integer;
begin
  Result := '';
  if not FileExists(AFileName) then
  begin
    Exit;
  end;
  SetLength(mBytes, cHeadBytes);
  try
    mStream := TFileStream.Create(AFileName, fmOpenRead or fmShareDenyNone);
    try
      mCount := mStream.Read(mBytes[0], cHeadBytes);
    finally
      mStream.Free;
    end;
  except
    // Der Editor ersetzt die Datei gerade.
    on E: EStreamError do
    begin
      mCount := 0;
    end;
  end;
  mEnd := 0;
  while (mEnd < mCount) and (mBytes[mEnd] <> cLineEnd) do
  begin
    Inc(mEnd);
  end;
  if mEnd < mCount then
  begin
    try
      Result := TEncoding.UTF8.GetString(mBytes, 0, mEnd);
    except
      // Beschädigte Datei: Delphi wirft bei ungültigem UTF-8, FPC ersetzt die Zeichen.
      on EEncodingError do
      begin
        Result := '';
      end;
    end;
  end;
end;

{ TCoreLibraryNames }

class function TCoreLibraryNames.StateOf(const ASettings: TServerSettings): TLibraryNameState;
begin
  if ASettings.IndexLibraryPaths then
  begin
    // Der volle Index enthält schon alle Namen der Bibliothek.
    Result := TLibraryNameState.Covered;
  end
  else if ASettings.IndexLibraryNames then
  begin
    Result := TLibraryNameState.Pending;
  end
  else
  begin
    Result := TLibraryNameState.Off;
  end;
end;

class function TCoreLibraryNames.DefinesOf(AWorkspace: TCoreWorkspace): TArray<string>;
var
  mProject: TProjectInfo;
begin
  Result := nil;
  if AWorkspace.State.Project(mProject) then
  begin
    Result := TIndexProjectFiles.LibraryDefines(mProject, AWorkspace.State.DelphiVersion);
  end;
end;

class function TCoreLibraryNames.CacheFileOf(AWorkspace: TCoreWorkspace; const ADefines: TArray<string>): string;
begin
  Result := TLibraryNameCache.FileFor(AWorkspace.Setup.CacheRoot, AWorkspace.State.DelphiVersion, ADefines);
end;

class function TCoreLibraryNames.StageFrom(const ASettings: TServerSettings;
  const ACacheFile: string): TLibraryNameStage;
var
  mUnits, mNames: Integer;
begin
  Result := TLibraryNameStage.Make(StateOf(ASettings), 0, 0);
  if (Result.State = TLibraryNameState.Pending) and
    TLibraryNameCache.ReadCounts(FirstLineOf(ACacheFile), mUnits, mNames) then
  begin
    Result := TLibraryNameStage.Make(TLibraryNameState.Ready, mUnits, mNames);
  end;
end;

class function TCoreLibraryNames.StageOf(AWorkspace: TCoreWorkspace): TLibraryNameStage;
begin
  Result := StageFrom(AWorkspace.Configuration.Settings, CacheFileOf(AWorkspace, DefinesOf(AWorkspace)));
end;

class function TCoreLibraryNames.UsableFunc(const ALookup: IUnitLookup; const AFileName: string): TUnitUsableFunc;
var
  mCatalog: IUnitFileCatalog;
  mFiles: TArray<TUnitFileEntry>;
begin
  Result := nil;
  if Supports(ALookup, IUnitFileCatalog, mCatalog) and mCatalog.TryUnitFiles(mFiles) then
  begin
    Result :=
      function(const AUnitName: string): Boolean
      begin
        Result := ALookup.Find(AUnitName, '', AFileName, [TUnitSource.Project]) <> TUnitAnswer.Missing;
      end;
  end;
end;

end.
