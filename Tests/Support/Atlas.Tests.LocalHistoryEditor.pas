unit Atlas.Tests.LocalHistoryEditor;

// Editor eines Tests zum lokalen Verlauf (#4005): offene Puffer vor den Dateien eines TLocalHistoryFolder. Eine
// Rücknahme schreibt wie die IDE in den offenen Puffer, sonst auf die Platte.

interface

uses
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store,
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits,
  Atlas.Plugin.Undo.Contract,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Restore,
  Atlas.IDE.VersionControl.LocalHistory.Hosting.Services,
  Atlas.Tests.LocalHistoryFolder;

type
  /// <summary>Puffer und Platte.</summary>
  TLocalHistoryEditor = class
  private
    FFolder: TLocalHistoryFolder;
    FBuffers: TArray<TAtlasLocalHistoryBuffer>;
    /// <summary>Stelle des Puffers AFileName; -1, wenn er nicht offen ist.</summary>
    function IndexOf(const AFileName: string): Integer;
    /// <summary>Schreibt AText in den Puffer AFileName, ohne Puffer auf die Platte, eine Minute nach der Uhr des
    /// Ordners.</summary>
    procedure WriteText(const AFileName, AText: string);
  public
    /// <summary>Editor ohne Puffer über AFolder.</summary>
    constructor Create(AFolder: TLocalHistoryFolder);
    /// <summary>Öffnet AName mit dem Text AText; ist die Datei schon offen, steht er danach darin.</summary>
    procedure TypeText(const AName, AText: string);
    /// <summary>Text der Datei AFileName: Puffer vor Platte, '' ohne.</summary>
    function CurrentText(const AFileName: string): string;
    /// <summary>Text des Puffers AName; '' ohne.</summary>
    function BufferText(const AName: string): string;
    /// <summary>Wendet AEdit an; das Ergebnis zählt die Dateien wie Base.</summary>
    function Apply(const AEdit: TLspWorkspaceEdit): TAtlasWorkspaceEditResult;
    /// <summary>Was AEdit ändern wird, wie Base es vorher meldet (IAtlasCodeEditsListener).</summary>
    function ChangesOf(const AEdit: TLspWorkspaceEdit): TArray<TAtlasFileChange>;
    /// <summary>Trägt in AServices ein, was der Editor beantwortet.</summary>
    procedure AddTo(var AServices: TAtlasLocalHistoryWindowServices); overload;
    /// <summary>Dasselbe für den Ablauf einer Rücknahme.</summary>
    procedure AddTo(var AServices: TAtlasLocalHistoryRestoreServices); overload;
    /// <summary>Alle offenen Puffer.</summary>
    property Buffers: TArray<TAtlasLocalHistoryBuffer> read FBuffers;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Atlas.Plugin.Files.Contract,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.Tests.LocalHistoryAccess;

{ TLocalHistoryEditor }

constructor TLocalHistoryEditor.Create(AFolder: TLocalHistoryFolder);
begin
  inherited Create;
  FFolder := AFolder;
end;

function TLocalHistoryEditor.IndexOf(const AFileName: string): Integer;
var
  mAt: Integer;
begin
  Result := -1;
  for mAt := 0 to High(FBuffers) do
  begin
    if FBuffers[mAt].FileName = AFileName then
    begin
      Result := mAt;
    end;
  end;
end;

procedure TLocalHistoryEditor.TypeText(const AName, AText: string);
begin
  if IndexOf(FFolder.PathOf(AName)) < 0 then
  begin
    TLocalHistoryBuffers.Add(FBuffers, FFolder, AName, AText);
  end
  else
  begin
    WriteText(FFolder.PathOf(AName), AText);
  end;
end;

procedure TLocalHistoryEditor.WriteText(const AFileName, AText: string);
var
  mAt: Integer;
begin
  mAt := IndexOf(AFileName);
  if mAt >= 0 then
  begin
    FBuffers[mAt].Text := AText;
  end
  else
  begin
    FFolder.Write(ExtractRelativePath(IncludeTrailingPathDelimiter(FFolder.Root), AFileName), AText,
      FFolder.Minute + 1);
  end;
end;

function TLocalHistoryEditor.CurrentText(const AFileName: string): string;
begin
  Result := '';
  if IndexOf(AFileName) >= 0 then
  begin
    Result := FBuffers[IndexOf(AFileName)].Text;
  end
  else if TFile.Exists(AFileName) then
  begin
    Result := TFile.ReadAllText(AFileName, TEncoding.UTF8);
  end;
end;

function TLocalHistoryEditor.BufferText(const AName: string): string;
begin
  Result := '';
  if IndexOf(FFolder.PathOf(AName)) >= 0 then
  begin
    Result := CurrentText(FFolder.PathOf(AName));
  end;
end;

function TLocalHistoryEditor.Apply(const AEdit: TLspWorkspaceEdit): TAtlasWorkspaceEditResult;
var
  mCreate: TLspFileOperation;
  mFile: TLspFileEdits;
begin
  Result := Default(TAtlasWorkspaceEditResult);
  for mCreate in AEdit.Operations do
  begin
    if TFile.Exists(mCreate.FileName) then
    begin
      raise EInvalidOpException.Create(mCreate.FileName + ' gibt es schon');
    end;
    WriteText(mCreate.FileName, '');
    Inc(Result.Files);
  end;
  for mFile in AEdit.Files do
  begin
    if CurrentText(mFile.FileName) <> '' then
    begin
      Inc(Result.Files);
    end;
    WriteText(mFile.FileName, TLspEdits.Apply(CurrentText(mFile.FileName), mFile.Edits));
  end;
end;

function TLocalHistoryEditor.ChangesOf(const AEdit: TLspWorkspaceEdit): TArray<TAtlasFileChange>;
var
  mFile: TLspFileEdits;
  mBefore, mAfter: TAtlasTextFileContent;
begin
  Result := nil;
  for mFile in AEdit.Files do
  begin
    mBefore := Default(TAtlasTextFileContent);
    mBefore.Text := CurrentText(mFile.FileName);
    mAfter := Default(TAtlasTextFileContent);
    mAfter.Text := TLspEdits.Apply(mBefore.Text, mFile.Edits);
    Result := Result + [TAtlasFileChange.Modified(mFile.FileName, mBefore, mAfter)];
  end;
end;

procedure TLocalHistoryEditor.AddTo(var AServices: TAtlasLocalHistoryWindowServices);
begin
  AServices.Buffers :=
    function(const ARoot: string; AOnlyUnsaved: Boolean): TArray<TAtlasLocalHistoryBuffer>
    begin
      Result := FBuffers;
    end;
  AServices.CurrentText :=
    function(AFileName: string): string
    begin
      Result := CurrentText(AFileName);
    end;
end;

procedure TLocalHistoryEditor.AddTo(var AServices: TAtlasLocalHistoryRestoreServices);
begin
  AServices.CurrentText :=
    function(AFileName: string): string
    begin
      Result := CurrentText(AFileName);
    end;
  AServices.InEditor :=
    function(AFileName: string): Boolean
    begin
      Result := IndexOf(AFileName) >= 0;
    end;
end;

end.
