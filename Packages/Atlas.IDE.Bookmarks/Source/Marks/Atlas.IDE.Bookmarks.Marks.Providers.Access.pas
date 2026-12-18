/// <summary>Erfüllt IAtlasMarksAccess für die Oberfläche über TAtlasIdeBookmarks und TAtlasIdeQuickBookmarks.</summary>
/// <remarks>
/// Erfüllt IAtlasMarksAccess (Vertrag des Features Marks) für die Oberfläche: Seitenfenster, Spalte der schnellen
/// Lesezeichen und Akkord rufen darüber die Logik (TAtlasIdeBookmarks, TAtlasIdeQuickBookmarks), ohne sie
/// einzubinden. Befehle aus dem Seitenfenster laufen abgesichert (TAtlasGuard, #493) für das Projekt, das das Fenster
/// zeigt. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Providers.Access;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.Bookmarks.Marks.Contract;

type
  TAtlasMarksAccess = class(TInterfacedObject, IAtlasMarksAccess)
  private
    FTextOf: TFunc<string, string>;
  public
    /// <summary>ATextOf: aktueller Text einer Datei (Puffer, sonst Platte) für die Codevorschau (#2560).</summary>
    constructor Create(const ATextOf: TFunc<string, string>);
    /// <inheritdoc/>
    procedure WindowReady;
    /// <inheritdoc/>
    procedure OpenBookmark(const AId: string);
    /// <inheritdoc/>
    procedure RenameBookmark(const AId, AName: string);
    /// <inheritdoc/>
    procedure DeleteBookmark(const AId: string);
    /// <inheritdoc/>
    procedure MoveBookmark(const AId, ABeforeId: string);
    /// <inheritdoc/>
    procedure NumberBookmark(const AId: string; ANumber: Integer);
    /// <inheritdoc/>
    function Filter(const AMarks: TArray<TAtlasBookmarkView>; const APattern: string): TArray<Integer>;
    /// <inheritdoc/>
    procedure ShowWindow;
    /// <inheritdoc/>
    procedure MarkDone(const AId: string; ADone: Boolean);
    /// <inheritdoc/>
    procedure NextOpen(const AGroupId: string);
    /// <inheritdoc/>
    procedure RemoveDone(const AGroupId: string);
    /// <inheritdoc/>
    procedure DeleteGroup(const AGroupId: string);
    /// <inheritdoc/>
    function PreviewOf(const AId: string): TAtlasCodeSnippet;
    /// <inheritdoc/>
    function Track(const AFileName, AText: string): Boolean;
    /// <inheritdoc/>
    procedure ColumnPainted(APainted: Boolean);
    /// <inheritdoc/>
    procedure ExpireStatus;
    /// <inheritdoc/>
    procedure ImportIde(const AFileName: string);
    /// <inheritdoc/>
    function NextNumber(const AFileName: string): Integer;
    /// <inheritdoc/>
    function ColumnMarksAt(const AFileName: string; ALine: Integer): TArray<TAtlasBookmarkView>;
    /// <inheritdoc/>
    function HasColumnMarks(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function NumberTargets(const AFileName: string): TArray<string>;
    /// <inheritdoc/>
    procedure ColumnClick(const AFileName: string; ALine: Integer);
    /// <inheritdoc/>
    procedure ColumnAssign(const AFileName: string; ALine, ANumber: Integer);
    /// <inheritdoc/>
    procedure ColumnName(const AFileName: string; ALine: Integer);
    /// <inheritdoc/>
    procedure ColumnRemove(const AFileName: string; ALine: Integer);
    /// <inheritdoc/>
    procedure ColumnRemoveFile(const AFileName: string);
    /// <inheritdoc/>
    procedure QuickToggle;
  end;

implementation

uses
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Bookmarks.Marks.Store,
  Atlas.IDE.Bookmarks.Marks.Service,
  Atlas.IDE.Bookmarks.Marks.Preview,
  Atlas.IDE.Bookmarks.Marks.GroupService,
  Atlas.IDE.Bookmarks.Marks.QuickService;

{ TAtlasMarksAccess }

constructor TAtlasMarksAccess.Create(const ATextOf: TFunc<string, string>);
begin
  inherited Create;
  FTextOf := ATextOf;
end;

procedure TAtlasMarksAccess.WindowReady;
begin
  TAtlasIdeBookmarks.RefreshWindow('');
end;

procedure TAtlasMarksAccess.OpenBookmark(const AId: string);
var
  mId: string;
begin
  mId := AId;
  TAtlasGuard.Run(TAtlasFeature.Bookmarks,
    procedure
    begin
      TAtlasIdeBookmarks.OpenBookmark(TAtlasIdeBookmarks.WindowProject, mId);
    end);
end;

procedure TAtlasMarksAccess.RenameBookmark(const AId, AName: string);
var
  mId, mName: string;
begin
  mId := AId;
  mName := AName;
  TAtlasGuard.Run(TAtlasFeature.Bookmarks,
    procedure
    begin
      TAtlasIdeBookmarks.RenameBookmark(TAtlasIdeBookmarks.WindowProject, mId, mName);
    end);
end;

procedure TAtlasMarksAccess.DeleteBookmark(const AId: string);
var
  mId: string;
begin
  mId := AId;
  TAtlasGuard.Run(TAtlasFeature.Bookmarks,
    procedure
    begin
      TAtlasIdeBookmarks.DeleteBookmark(TAtlasIdeBookmarks.WindowProject, mId);
    end);
end;

procedure TAtlasMarksAccess.MoveBookmark(const AId, ABeforeId: string);
var
  mId, mBeforeId: string;
begin
  mId := AId;
  mBeforeId := ABeforeId;
  TAtlasGuard.Run(TAtlasFeature.Bookmarks,
    procedure
    begin
      TAtlasIdeBookmarks.MoveBookmark(TAtlasIdeBookmarks.WindowProject, mId, mBeforeId);
    end);
end;

procedure TAtlasMarksAccess.NumberBookmark(const AId: string; ANumber: Integer);
var
  mId: string;
begin
  mId := AId;
  TAtlasGuard.Run(TAtlasFeature.QuickBookmarks,
    procedure
    begin
      TAtlasIdeBookmarks.AssignNumber(TAtlasIdeBookmarks.WindowProject, mId, ANumber);
    end);
end;

function TAtlasMarksAccess.Filter(const AMarks: TArray<TAtlasBookmarkView>; const APattern: string): TArray<Integer>;
begin
  Result := TAtlasBookmarks.FilterViews(AMarks, APattern);
end;

procedure TAtlasMarksAccess.ShowWindow;
begin
  TAtlasIdeBookmarks.ShowWindow;
end;

procedure TAtlasMarksAccess.MarkDone(const AId: string; ADone: Boolean);
var
  mId: string;
begin
  mId := AId;
  TAtlasGuard.Run(TAtlasFeature.Bookmarks,
    procedure
    begin
      TAtlasIdeBookmarkGroups.MarkDone(mId, ADone);
    end);
end;

procedure TAtlasMarksAccess.NextOpen(const AGroupId: string);
var
  mGroup: string;
begin
  mGroup := AGroupId;
  TAtlasGuard.Run(TAtlasFeature.Bookmarks,
    procedure
    begin
      TAtlasIdeBookmarkGroups.NextOpenIn(mGroup);
    end);
end;

procedure TAtlasMarksAccess.RemoveDone(const AGroupId: string);
var
  mGroup: string;
begin
  mGroup := AGroupId;
  TAtlasGuard.Run(TAtlasFeature.Bookmarks,
    procedure
    begin
      TAtlasIdeBookmarkGroups.RemoveDone(mGroup);
    end);
end;

procedure TAtlasMarksAccess.DeleteGroup(const AGroupId: string);
var
  mGroup: string;
begin
  mGroup := AGroupId;
  TAtlasGuard.Run(TAtlasFeature.Bookmarks,
    procedure
    begin
      TAtlasIdeBookmarkGroups.DeleteGroup(mGroup);
    end);
end;

function TAtlasMarksAccess.PreviewOf(const AId: string): TAtlasCodeSnippet;
begin
  Result := TAtlasCodeSnippet.None;
  if TAtlasIdeBookmarks.Running and (TAtlasIdeBookmarks.WindowProject <> '') then
  begin
    Result := TAtlasBookmarkPreviews.PreviewOf(TAtlasIdeBookmarks.List(TAtlasIdeBookmarks.WindowProject), AId,
      FTextOf);
  end;
end;

function TAtlasMarksAccess.Track(const AFileName, AText: string): Boolean;
begin
  Result := TAtlasIdeBookmarks.Track(AFileName, AText);
end;

procedure TAtlasMarksAccess.ColumnPainted(APainted: Boolean);
begin
  TAtlasIdeBookmarks.ColumnPainted(APainted);
end;

procedure TAtlasMarksAccess.ExpireStatus;
begin
  TAtlasIdeBookmarks.ExpireStatus;
end;

procedure TAtlasMarksAccess.ImportIde(const AFileName: string);
begin
  TAtlasIdeQuickBookmarks.ImportIde(AFileName);
end;

function TAtlasMarksAccess.NextNumber(const AFileName: string): Integer;
begin
  Result := TAtlasIdeQuickBookmarks.NextNumber(AFileName);
end;

function TAtlasMarksAccess.ColumnMarksAt(const AFileName: string; ALine: Integer): TArray<TAtlasBookmarkView>;
begin
  Result := TAtlasIdeQuickBookmarks.ColumnMarksAt(AFileName, ALine);
end;

function TAtlasMarksAccess.HasColumnMarks(const AFileName: string): Boolean;
begin
  Result := TAtlasIdeQuickBookmarks.HasColumnMarks(AFileName);
end;

function TAtlasMarksAccess.NumberTargets(const AFileName: string): TArray<string>;
begin
  Result := TAtlasIdeQuickBookmarks.NumberTargets(AFileName);
end;

procedure TAtlasMarksAccess.ColumnClick(const AFileName: string; ALine: Integer);
begin
  TAtlasIdeQuickBookmarks.ColumnClick(AFileName, ALine);
end;

procedure TAtlasMarksAccess.ColumnAssign(const AFileName: string; ALine, ANumber: Integer);
begin
  TAtlasIdeQuickBookmarks.ColumnAssign(AFileName, ALine, ANumber);
end;

procedure TAtlasMarksAccess.ColumnName(const AFileName: string; ALine: Integer);
begin
  TAtlasIdeQuickBookmarks.ColumnName(AFileName, ALine);
end;

procedure TAtlasMarksAccess.ColumnRemove(const AFileName: string; ALine: Integer);
begin
  TAtlasIdeQuickBookmarks.ColumnRemove(AFileName, ALine);
end;

procedure TAtlasMarksAccess.ColumnRemoveFile(const AFileName: string);
begin
  TAtlasIdeQuickBookmarks.ColumnRemoveFile(AFileName);
end;

procedure TAtlasMarksAccess.QuickToggle;
begin
  TAtlasIdeQuickBookmarks.QuickToggle;
end;

end.
