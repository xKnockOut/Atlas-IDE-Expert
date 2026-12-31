/// <summary>Rücknahme aus dem lokalen Verlauf als Workspace-Edit (#4005).</summary>
/// <remarks>
/// Der Edit läuft über denselben Weg wie jeder Atlas-Umbau: Vorschau, ein Schritt im Editor je Datei und ein Eintrag im
/// Änderungsprotokoll. Vorbild ist TAtlasGeneratedNotices.Restore.
/// - Grundlage ist der Text von jetzt, der Puffer vor der Platte. Er steht in Bases, damit das Fenster vor dem Anwenden
///   erkennt, was sich inzwischen geändert hat.
/// - Eine vorhandene Datei behält Kodierung und Art der Zeilenenden, eine gelöschte bekommt die Kodierung des Stands.
///   Steht jetzt nur ASCII ohne BOM darin, ist an ihr keine Kodierung zu erkennen: Bringt der Stand Umlaute zurück,
///   kommt auch seine Kodierung wieder.
/// - Projektdateien bekommen ihren alten Text wörtlich, und eine wieder angelegte Unit trägt Atlas in kein Projekt ein
///   (TLspWorkspaceEdit.Verbatim): Ob sie dazugehört, steht in der Projektdatei.
/// - Atlas löscht nichts und schreibt nichts, was dabei Zeichen verlöre: Solche Dateien stehen in Skipped. Ebenso
///   Dateien, die der Verlauf nicht mehr festhält, denn deren jetziger Inhalt fehlte in der Marke „vor Rücknahme“.
///   </remarks>
unit Atlas.IDE.VersionControl.LocalHistory.Internals.Restore;

interface

uses
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Store,
  Atlas.IDE.VersionControl.LocalHistory.Contract.Plan;

type
  /// <summary>Rücknahme hinter IAtlasLocalHistoryPlan; die Einzelheiten stehen dort.</summary>
  TAtlasLocalHistoryRestorePlan = class
  public
    /// <summary>Plant die Rücknahme ARequest.</summary>
    class function Restore(const AHistory: IAtlasLocalHistory;
      const ARequest: TAtlasLocalHistoryRestoreRequest): TAtlasLocalHistoryRestore; static;
    /// <summary>Umgang mit nicht offenen Dateien.</summary>
    class function Policy(const ARestore: TAtlasLocalHistoryRestore; AWanted: TAtlasUnopenedPolicy;
      AJournal: Boolean): TAtlasUnopenedPolicy; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Text.Encoding,
  Atlas.Text.Lines,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Files.Contract,
  Atlas.Plugin.Files.TextFile,
  Atlas.Plugin.Lsp.Contract.WorkspaceEdits,
  Atlas.Plugin.Lsp.WorkspaceEdits,
  Atlas.IDE.VersionControl.LocalHistory.Internals.Current,
  Atlas.IDE.VersionControl.LocalHistory.Internals.Plan;

type
  /// <summary>Eine Rücknahme im Aufbau.</summary>
  TRestoring = class
  private
    FHistory: IAtlasLocalHistory;
    FResult: TAtlasLocalHistoryRestore;
    /// <summary>Lässt die Datei ARow aus.</summary>
    procedure Skip(const ARow: TAtlasLocalHistoryFileRow; AReason: TAtlasLocalHistorySkip; const AError: string);
    /// <summary>Nimmt die Datei AFileName mit dem jetzigen Text ANow auf; sie bekommt den Text AThen.</summary>
    procedure Change(const AFileName, ANow, AThen: string);
    /// <summary>Die Datei ARow gibt es nicht mehr: legt sie mit AThen neu an.</summary>
    procedure Recreate(const ARow: TAtlasLocalHistoryFileRow; const AThen: TAtlasTextFileContent);
    /// <summary>Die Datei ARow gibt es: stellt den Text AThen her, in der Kodierung nach EncodingFor.</summary>
    procedure Rewrite(const ARow: TAtlasLocalHistoryFileRow; const ACurrent: TAtlasLocalHistoryCurrent;
      const AThen: TAtlasTextFileContent);
    /// <summary>Hat die Datei ARow jetzt einen Inhalt, den die Marke „vor Rücknahme“ nicht festhielte? Dann steht sie
    /// danach in Skipped.</summary>
    function IsUnkept(const ARow: TAtlasLocalHistoryFileRow; const ACurrent: TAtlasLocalHistoryCurrent): Boolean;
  public
    /// <summary>Rücknahme aus AHistory auf den Stand AEntry.</summary>
    constructor Create(const AHistory: IAtlasLocalHistory; const AEntry: TAtlasLocalHistoryEntry);
    /// <summary>Nimmt die Datei ARow auf; ABuffers sind die offenen Puffer.</summary>
    procedure Add(const ARow: TAtlasLocalHistoryFileRow; const ABuffers: TArray<TAtlasLocalHistoryBuffer>);
    /// <summary>Das Ergebnis.</summary>
    property Restore: TAtlasLocalHistoryRestore read FResult;
  end;

/// <summary>AThen mit den Zeilenenden von ANow. Sind es dieselben oder hat ANow keine oder gemischte, bleibt AThen
/// genau wie es war, auch mit gemischten.</summary>
function WithLineBreaksOf(const ANow, AThen: string): string;
var
  mBreak: string;
begin
  Result := AThen;
  mBreak := TTextLines.LineBreakOf(ANow);
  if not (TTextLines.KindOf(ANow) in [TTextLineBreak.None, TTextLineBreak.Mixed]) and
    (mBreak <> TTextLines.LineBreakOf(AThen)) then
  begin
    Result := TTextLines.NormalizeLineBreaks(AThen, mBreak);
  end;
end;

/// <summary>Besteht AText nur aus ASCII?</summary>
function IsAscii(const AText: string): Boolean;
begin
  Result := TTextEncodingProbe.IsAscii(TEncoding.UTF8.GetBytes(AText));
end;

/// <summary>Kodierung und Codepage, in der die Datei mit dem jetzigen Inhalt ANow den Stand AThen bekommt: ihre eigene,
/// außer an ihr ist keine zu erkennen und AThen braucht eine (ANSI ist nur, was kein UTF-8 ist). Der Text ist der von
/// ANow.</summary>
function EncodingFor(const ANow, AThen: TAtlasTextFileContent): TAtlasTextFileContent;
begin
  Result := ANow;
  if (ANow.Encoding in [TAtlasTextEncoding.Utf8, TAtlasTextEncoding.Ansi]) and IsAscii(ANow.Text) and
    ((AThen.Encoding = TAtlasTextEncoding.Ansi) or not IsAscii(AThen.Text)) then
  begin
    Result.Encoding := AThen.Encoding;
    Result.CodePage := AThen.CodePage;
  end;
end;

/// <summary>Überlebt AText das Schreiben in der Kodierung von AContent? Nur eine ANSI-Codepage verliert Zeichen.
/// </summary>
function KeepsText(const AContent: TAtlasTextFileContent; const AText: string): Boolean;
var
  mContent: TAtlasTextFileContent;
begin
  Result := AContent.Encoding <> TAtlasTextEncoding.Ansi;
  if not Result then
  begin
    mContent := AContent;
    mContent.Text := AText;
    Result := TAtlasTextFile.Decode(TAtlasTextFile.Encode(mContent), mContent.CodePage).Text = AText;
  end;
end;

{ TRestoring }

constructor TRestoring.Create(const AHistory: IAtlasLocalHistory; const AEntry: TAtlasLocalHistoryEntry);
begin
  inherited Create;
  FHistory := AHistory;
  FResult.Entry := AEntry;
  FResult.Edit.Verbatim := True;
end;

procedure TRestoring.Skip(const ARow: TAtlasLocalHistoryFileRow; AReason: TAtlasLocalHistorySkip;
  const AError: string);
var
  mSkipped: TAtlasLocalHistorySkipped;
begin
  mSkipped.FileName := ARow.FileName;
  mSkipped.Relative := ARow.Relative;
  mSkipped.Reason := AReason;
  mSkipped.Error := AError;
  FResult.Skipped := FResult.Skipped + [mSkipped];
end;

procedure TRestoring.Change(const AFileName, ANow, AThen: string);
var
  mBase: TAtlasLocalHistoryBase;
begin
  mBase.FileName := AFileName;
  mBase.Text := ANow;
  FResult.Bases := FResult.Bases + [mBase];
  if ANow <> AThen then
  begin
    FResult.Edit.Files := FResult.Edit.Files + TLspEdits.Between(AFileName, ANow, AThen).Files;
  end;
end;

procedure TRestoring.Recreate(const ARow: TAtlasLocalHistoryFileRow; const AThen: TAtlasTextFileContent);
var
  mCreate: TLspFileOperation;
begin
  mCreate := Default(TLspFileOperation);
  mCreate.Kind := TLspFileOperationKind.Create;
  mCreate.FileName := ARow.FileName;
  mCreate.HasEncoding := True;
  mCreate.Encoding := AThen;
  mCreate.Encoding.Text := '';
  FResult.Edit.Operations := FResult.Edit.Operations + [mCreate];
  Change(ARow.FileName, '', AThen.Text);
end;

function TRestoring.IsUnkept(const ARow: TAtlasLocalHistoryFileRow;
  const ACurrent: TAtlasLocalHistoryCurrent): Boolean;
begin
  Result := True;
  if not FHistory.Accepts(ARow.FileName) then
  begin
    Skip(ARow, TAtlasLocalHistorySkip.Excluded, '');
  end
  else if ACurrent.IsTooLarge then
  begin
    Skip(ARow, TAtlasLocalHistorySkip.TooLarge, '');
  end
  else
  begin
    Result := False;
  end;
end;

procedure TRestoring.Rewrite(const ARow: TAtlasLocalHistoryFileRow; const ACurrent: TAtlasLocalHistoryCurrent;
  const AThen: TAtlasTextFileContent);
var
  mNow: TAtlasLocalHistoryContent;
  mEncoding: TLspFileEncoding;
  mText: string;
begin
  mNow := ACurrent.Read;
  mText := WithLineBreaksOf(mNow.Decoded.Text, AThen.Text);
  mEncoding.FileName := ARow.FileName;
  mEncoding.Encoding := EncodingFor(mNow.Decoded, AThen);
  if mNow.Error <> '' then
  begin
    Skip(ARow, TAtlasLocalHistorySkip.Unreadable, mNow.Error);
  end
  else if mText = mNow.Decoded.Text then
  begin
    if not ACurrent.Stamp.Exists then
    begin
      Skip(ARow, TAtlasLocalHistorySkip.Unsaved, '');
    end;
  end
  else if not ACurrent.Buffered and not KeepsText(mEncoding.Encoding, mText) then
  begin
    // Einen Puffer schreibt die IDE und fragt dabei selbst nach der Kodierung.
    Skip(ARow, TAtlasLocalHistorySkip.Encoding, '');
  end
  else
  begin
    Change(ARow.FileName, mNow.Decoded.Text, mText);
    if not ACurrent.Buffered and ((mEncoding.Encoding.Encoding <> mNow.Decoded.Encoding) or
      (mEncoding.Encoding.CodePage <> mNow.Decoded.CodePage)) then
    begin
      FResult.Edit.Encodings := FResult.Edit.Encodings + [mEncoding];
    end;
  end;
end;

procedure TRestoring.Add(const ARow: TAtlasLocalHistoryFileRow; const ABuffers: TArray<TAtlasLocalHistoryBuffer>);
const
  cReasons: array[Boolean] of TAtlasLocalHistorySkip = (TAtlasLocalHistorySkip.Created,
    TAtlasLocalHistorySkip.Unknown);
var
  mCurrent: TAtlasLocalHistoryCurrent;
  mThen: TAtlasLocalHistoryContent;
begin
  mCurrent := TAtlasLocalHistoryCurrent.Look(ARow.FileName, ABuffers);
  if not ARow.Known or ARow.Version.Deleted then
  begin
    if mCurrent.Exists then
    begin
      Skip(ARow, cReasons[ARow.Baseline], '');
    end;
  end
  else if not mCurrent.HasHash(ARow.Version.Hash) and not IsUnkept(ARow, mCurrent) then
  begin
    mThen := FHistory.ReadContent(ARow.FileName, ARow.Version);
    if mThen.Error <> '' then
    begin
      Skip(ARow, TAtlasLocalHistorySkip.Unreadable, mThen.Error);
    end
    else if mCurrent.Exists then
    begin
      Rewrite(ARow, mCurrent, mThen.Decoded);
    end
    else
    begin
      Recreate(ARow, mThen.Decoded);
    end;
  end;
end;

{ TAtlasLocalHistoryRestorePlan }

class function TAtlasLocalHistoryRestorePlan.Restore(const AHistory: IAtlasLocalHistory;
  const ARequest: TAtlasLocalHistoryRestoreRequest): TAtlasLocalHistoryRestore;
var
  mIndex: TAtlasLocalHistoryIndex;
  mRestoring: TRestoring;
  mRow: TAtlasLocalHistoryFileRow;
begin
  mIndex := AHistory.Index;
  mRestoring := TRestoring.Create(AHistory, TAtlasLocalHistoryPlan.EntryOf(mIndex, ARequest.EntryId));
  try
    for mRow in TAtlasLocalHistoryPlan.Files(mIndex, AHistory.Root, ARequest.EntryId, ARequest.Buffers) do
    begin
      if (ARequest.FileName = '') or TPathKeys.Same(ARequest.FileName, mRow.FileName) then
      begin
        mRestoring.Add(mRow, ARequest.Buffers);
      end;
    end;
    Result := mRestoring.Restore;
  finally
    mRestoring.Free;
  end;
end;

class function TAtlasLocalHistoryRestorePlan.Policy(const ARestore: TAtlasLocalHistoryRestore;
  AWanted: TAtlasUnopenedPolicy; AJournal: Boolean): TAtlasUnopenedPolicy;
var
  mBase: TAtlasLocalHistoryBase;
begin
  Result := AWanted;
  if not AJournal or ((Length(ARestore.Bases) = 1) and (ARestore.Edit.Operations = nil)) then
  begin
    Result := TAtlasUnopenedPolicy.OpenInEditor;
  end;
  for mBase in ARestore.Bases do
  begin
    if MatchText(ExtractFileExt(mBase.FileName), ['.dfm', '.fmx']) then
    begin
      Result := TAtlasUnopenedPolicy.WriteToDisk;
    end;
  end;
end;

end.
