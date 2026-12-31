/// <summary>Befehl atlas.server.dcuCheck (#552): sucht veraltete, doppelte und fremde .dcu-Dateien im Suchpfad eines
/// Projekts.</summary>
/// <remarks>
/// Das Plugin liefert die Ordner (aus den Projektoptionen und den Bibliotheksoptionen der IDE, Makros aufgelöst), der
/// Server liest die Ordner und die Köpfe der Dateien. Argument: [{"outputFolder": Pfad, "searchPaths": [Pfad],
/// "libraryPaths": [Pfad], "installFolder": Pfad, "units": [Name]}]; units leer = alle. Antwort:
///   { folders, files, foreignChecked,
///     findings: [{ kind: "duplicate" | "stale" | "foreign", unit,
///                  files: [{ file, name, date, role: "output" | "search" | "library" | "install", removable }],
///                  source, sourceDate (stale), header, reference (foreign) }] }
/// Die Logik liegt in Atlas.Common.Projects.DcuCheck; die Dateizugriffe reicht die Shell herein.</remarks>
unit Lsp.Adapters.DcuCheck;

interface

uses
  System.SysUtils,
  System.JSON,
  Atlas.Common.Projects.DcuCheck,
  Atlas.Common.JsonRpc.Contract.Commands;

type
  TLspDcuCheck = class(TInterfacedObject, IServerCommandFeature)
  public const
    cCommand = 'atlas.server.dcuCheck';
  private
    FList: TDcuListFolder;
    FReadHeader: TDcuReadHeader;
    /// <summary>Beantwortet den Befehl; der Aufrufer übernimmt das Ergebnis.</summary>
    function Execute(const AArguments: TJSONArray): TJSONValue;
  public
    /// <summary>Zählt die Ordner mit AList auf und liest den Anfang einer .dcu mit AReadHeader.</summary>
    constructor Create(const AList: TDcuListFolder; const AReadHeader: TDcuReadHeader);
    /// <summary>Meldet den Befehl nebenläufig an; er liest nur.</summary>
    procedure RegisterCommands(const ARegistrar: IServerCommandRegistrar);
    /// <summary>Antwort wie im Kopf beschrieben; EJsonRpcError ohne Argumente. Der Aufrufer übernimmt das Objekt.
    /// </summary>
    class function Run(const AArguments: TJSONArray; const AList: TDcuListFolder;
      const AReadHeader: TDcuReadHeader): TJSONObject; static;
  end;

implementation

uses
  System.Generics.Collections,
  Atlas.Text.Json,
  Atlas.Common.JsonRpc.Contract,
  Atlas.Common.Localization.Texts;

{$SCOPEDENUMS ON}

type
  /// <summary>Texte der Unit in beiden Sprachen (#1458).</summary>
  TLspDcuCheckText = (NoArguments);

const
  cTexts: array[TLspDcuCheckText] of TAtlasText = (
    (De: 'Es wurden keine Ordner zum Prüfen angegeben.'; En: 'No folders to check were given.'));

{$SCOPEDENUMS OFF}

const
  cKindNames: array[TDcuFindingKind] of string = ('duplicate', 'stale', 'foreign');
  cRoleNames: array[TDcuFolderRole] of string = ('output', 'search', 'library', 'install');
  cDateFormat = 'yyyy"-"mm"-"dd" "hh":"nn":"ss';

function DateText(AStamp: TDateTime): string;
begin
  Result := FormatDateTime(cDateFormat, AStamp, TFormatSettings.Invariant);
end;

function InputOf(AOptions: TJSONObject): TDcuCheckInput;
begin
  Result := Default(TDcuCheckInput);
  Result.OutputFolder := TJsonRead.Text(AOptions, 'outputFolder');
  Result.SearchFolders := TJsonRead.Strings(AOptions, 'searchPaths');
  Result.LibraryFolders := TJsonRead.Strings(AOptions, 'libraryPaths');
  Result.InstallFolder := TJsonRead.Text(AOptions, 'installFolder');
  Result.Units := TJsonRead.Strings(AOptions, 'units');
end;

function FileJson(const AFile: TDcuFile): TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('file', AFile.FileName);
  Result.AddPair('name', ExtractFileName(AFile.FileName));
  Result.AddPair('date', DateText(AFile.Stamp));
  Result.AddPair('role', cRoleNames[AFile.Role]);
  Result.AddPair('removable', TJSONBool.Create(AFile.Removable));
end;

function FindingJson(const AFinding: TDcuFinding): TJSONObject;
var
  mFiles: TJSONArray;
  mFile: TDcuFile;
begin
  Result := TJSONObject.Create;
  Result.AddPair('kind', cKindNames[AFinding.Kind]);
  Result.AddPair('unit', AFinding.UnitName);
  mFiles := TJSONArray.Create;
  for mFile in AFinding.Files do
  begin
    mFiles.AddElement(FileJson(mFile));
  end;
  Result.AddPair('files', mFiles);
  if AFinding.Kind = TDcuFindingKind.Stale then
  begin
    Result.AddPair('source', AFinding.Source);
    Result.AddPair('sourceDate', DateText(AFinding.SourceStamp));
  end;
  if AFinding.Kind = TDcuFindingKind.ForeignVersion then
  begin
    Result.AddPair('header', AFinding.Header);
    Result.AddPair('reference', AFinding.Reference);
  end;
end;

function ResultJson(const AResult: TDcuCheckResult): TJSONObject;
var
  mFindings: TJSONArray;
  mFinding: TDcuFinding;
begin
  mFindings := TJSONArray.Create;
  for mFinding in AResult.Findings do
  begin
    mFindings.AddElement(FindingJson(mFinding));
  end;
  Result := TJSONObject.Create;
  Result.AddPair('folders', TJSONNumber.Create(AResult.Folders));
  Result.AddPair('files', TJSONNumber.Create(AResult.Files));
  Result.AddPair('foreignChecked', TJSONBool.Create(AResult.ForeignChecked));
  Result.AddPair('findings', mFindings);
end;

{ TLspDcuCheck }

constructor TLspDcuCheck.Create(const AList: TDcuListFolder; const AReadHeader: TDcuReadHeader);
begin
  inherited Create;
  FList := AList;
  FReadHeader := AReadHeader;
end;

function TLspDcuCheck.Execute(const AArguments: TJSONArray): TJSONValue;
begin
  Result := Run(AArguments, FList, FReadHeader);
end;

procedure TLspDcuCheck.RegisterCommands(const ARegistrar: IServerCommandRegistrar);
begin
  ARegistrar.RegisterConcurrent(cCommand, Execute);
end;

class function TLspDcuCheck.Run(const AArguments: TJSONArray; const AList: TDcuListFolder;
  const AReadHeader: TDcuReadHeader): TJSONObject;
var
  mOptions: TJSONObject;
begin
  mOptions := nil;
  if (AArguments <> nil) and (AArguments.Count > 0) then
  begin
    mOptions := TJsonRead.AsObject(AArguments.Items[0]);
  end;
  if mOptions = nil then
  begin
    raise EJsonRpcError.Create(TJsonRpcErrorCode.cInvalidParams, cTexts[TLspDcuCheckText.NoArguments].Text);
  end;
  Result := ResultJson(TDcuCheck.Run(InputOf(mOptions), AList, AReadHeader));
end;

initialization
  TAtlasTextTables.Add('Lsp.Adapters.DcuCheck', cTexts);

end.
