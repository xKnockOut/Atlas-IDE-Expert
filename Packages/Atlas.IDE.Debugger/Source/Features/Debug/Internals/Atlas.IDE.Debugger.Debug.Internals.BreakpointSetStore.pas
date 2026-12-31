/// <summary>Ablage der Haltepunkt-Sätze eines Projekts: laden, speichern und löschen, ohne IDE.</summary>
/// <remarks>
/// Haltepunkt-Sätze (#586), Ablage: je Satz eine Datei unter .atlas/breakpoints im übergebenen Projektordner
/// (TAtlasBreakpointSets.FileFor), Format und Pfade nach TAtlasBreakpointSets. Meldungen zeigt
/// Atlas.IDE.Debugger.Debug.Hosting.BreakpointSets.</remarks>
unit Atlas.IDE.Debugger.Debug.Internals.BreakpointSetStore;

interface

uses
  Atlas.IDE.Debugger.Debug.Contract.BreakpointSets;

type
  /// <summary>Setzt IAtlasBreakpointSetStore um.</summary>
  TAtlasBreakpointSetStore = class(TInterfacedObject, IAtlasBreakpointSetStore)
  private
    FProjectFolder: string;
  public
    /// <summary>Ablage im Projektordner AProjectFolder; liest noch nichts.</summary>
    constructor Create(const AProjectFolder: string);
    /// <inheritdoc/>
    function Load(out AUnusable: TArray<string>): TAtlasBreakpointSetList;
    /// <inheritdoc/>
    function Save(const ASet: TAtlasBreakpointSet; out AError: string): Boolean;
    /// <inheritdoc/>
    function Delete(const ASet: TAtlasBreakpointSet; out AError: string): Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Generics.Collections,
  Atlas.Plugin.Files.DataFile,
  Atlas.IDE.Debugger.Debug.Internals.BreakpointSets;

{ TAtlasBreakpointSetStore }

constructor TAtlasBreakpointSetStore.Create(const AProjectFolder: string);
begin
  inherited Create;
  FProjectFolder := AProjectFolder;
end;

function TAtlasBreakpointSetStore.Load(out AUnusable: TArray<string>): TAtlasBreakpointSetList;
var
  mFolder, mFile, mJson: string;
  mFiles: TArray<string>;
  mSet: TAtlasBreakpointSet;
begin
  Result := nil;
  AUnusable := nil;
  mFolder := TAtlasBreakpointSets.Folder(FProjectFolder);
  if not TDirectory.Exists(mFolder) then
  begin
    Exit;
  end;
  mFiles := TDirectory.GetFiles(mFolder, '*.json');
  TArray.Sort<string>(mFiles);
  for mFile in mFiles do
  begin
    if not TAtlasDataFile.TryRead(mFile, mJson) then
    begin
      Continue;
    end;
    if TAtlasBreakpointSets.Parse(mJson, FProjectFolder, TPath.GetFileNameWithoutExtension(mFile), mSet) then
    begin
      mSet.FileName := TPath.GetFileName(mFile);
      Result := Result + [mSet];
    end
    else
    begin
      AUnusable := AUnusable + [TPath.GetFileNameWithoutExtension(mFile)];
    end;
  end;
end;

function TAtlasBreakpointSetStore.Save(const ASet: TAtlasBreakpointSet; out AError: string): Boolean;
begin
  AError := '';
  Result := False;
  try
    TAtlasDataFile.Write(TAtlasBreakpointSets.FileFor(FProjectFolder, ASet.Name),
      TAtlasBreakpointSets.ToJson(ASet, FProjectFolder));
    Result := True;
  except
    on E: Exception do
      AError := E.Message;
  end;
end;

function TAtlasBreakpointSetStore.Delete(const ASet: TAtlasBreakpointSet; out AError: string): Boolean;
begin
  AError := '';
  Result := False;
  try
    TFile.Delete(TPath.Combine(TAtlasBreakpointSets.Folder(FProjectFolder), TPath.GetFileName(ASet.FileName)));
    Result := True;
  except
    on E: Exception do
      AError := E.Message;
  end;
end;

end.
