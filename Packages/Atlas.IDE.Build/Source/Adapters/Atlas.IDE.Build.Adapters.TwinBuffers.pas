/// <summary>Ungespeicherte Dateien der IDE für den Bau-Zwilling: Texte aus Editor und Designer, geänderte
/// Projekte.</summary>
/// <remarks>
/// Setzt IAtlasTwinBuffers (#2303) mit der Open Tools API um; gelesen wird vor jedem Lauf, der eine Kopie des
/// Arbeitsstands baut.
/// - Ein geändertes Formular im Designer kommt als Text dazu. Hängt es von einem Vorfahren ab (geerbt, eingebetteter
///   Frame), gilt der gespeicherte Stand: Der Designer liefert nur ganze Komponenten.
/// - Projektdateien (.dproj, .groupproj) haben keinen Puffer; UnsavedProjects nennt sie.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Build.Adapters.TwinBuffers;

interface

uses
  Atlas.Plugin.Build.Contract.Twin,
  Atlas.IDE.Build.Twin.Contract.Jobs;

type
  /// <summary>Liest die ungespeicherten Dateien aus der IDE.</summary>
  TAtlasTwinIdeBuffers = class(TInterfacedObject, IAtlasTwinBuffers)
  public
    /// <inheritdoc/>
    function Unsaved: TArray<TAtlasTwinBuffer>;
    /// <inheritdoc/>
    function UnsavedProjects: TArray<string>;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Build.TwinSnapshot,
  Atlas.Plugin.Files.TextFile,
  Atlas.ToolsApi.Files.DirtyExport,
  Atlas.ToolsApi.Files.Service,
  Atlas.ToolsApi.Forms.FormDesigner;

/// <summary>Text des geänderten Formulars AFileName im Designer; False, wenn der gespeicherte Stand gilt (hängt von
/// einem Vorfahren ab, nicht lesbar oder nicht im Designer).</summary>
function DesignerText(const AFileName: string; out AText: string): Boolean;
var
  mSaved: string;
begin
  AText := '';
  Result := not FileExists(AFileName) or
    (TAtlasIdeFiles.SourceText(AFileName, mSaved) and not TAtlasTwinSnapshot.FormHasAncestor(mSaved));
  Result := Result and TAtlasIdeForms.IsOpen(AFileName) and TAtlasIdeForms.CurrentText(AFileName, AText);
end;

/// <summary>Ungespeicherter Text von AFileName; False ohne Puffer und ohne brauchbaren Stand im Designer.</summary>
function UnsavedText(const AFileName: string; out AText: string): Boolean;
begin
  AText := '';
  if TAtlasIdeFiles.BufferOf(AFileName) <> nil then
  begin
    Result := TAtlasIdeFiles.SourceText(AFileName, AText);
    Exit;
  end;
  Result := TAtlasIdeFiles.IsFormFile(AFileName) and DesignerText(AFileName, AText);
end;

{ TAtlasTwinIdeBuffers }

function TAtlasTwinIdeBuffers.Unsaved: TArray<TAtlasTwinBuffer>;
var
  mFile, mText: string;
  mContent: TAtlasTextFileContent;
  mBuffer: TAtlasTwinBuffer;
begin
  Result := nil;
  for mFile in TAtlasDirtyExport.ModifiedFiles do
  begin
    if TAtlasIdeFiles.IsProjectFile(mFile) or not UnsavedText(mFile, mText) then
    begin
      Continue;
    end;
    mContent := TAtlasIdeFiles.DiskEncoding(mFile);
    mContent.Text := mText;
    mBuffer.FileName := mFile;
    mBuffer.Content := TAtlasTextFile.Encode(mContent);
    Result := Result + [mBuffer];
  end;
end;

function TAtlasTwinIdeBuffers.UnsavedProjects: TArray<string>;
var
  mFile: string;
  mModule: IOTAModule;
begin
  Result := nil;
  for mFile in TAtlasIdeFiles.GroupProjectFiles do
  begin
    mModule := TAtlasIdeFiles.ProjectModule(mFile);
    if (mModule <> nil) and TAtlasIdeFiles.ProjectModified(mModule) then
    begin
      Result := Result + [mFile];
    end;
  end;
end;

end.
