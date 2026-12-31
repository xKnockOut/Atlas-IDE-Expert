/// <summary>Erfüllt IAtlasMarksAccess für die Oberfläche über TAtlasIdeBookmarks und FQuick.</summary>
/// <remarks>
/// Erfüllt IAtlasMarksAccess (Vertrag des Features Marks) für die Oberfläche: Seitenfenster, Spalte der schnellen
/// Lesezeichen und Akkord rufen darüber die Logik (TAtlasIdeBookmarks, TAtlasIdeQuickBookmarks), ohne sie
/// einzubinden. Befehle aus dem Seitenfenster laufen abgesichert (TAtlasGuard, #493) für das Projekt, das das Fenster
/// zeigt. Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Internals.Access;

interface

uses
  Atlas.Plugin.Editor.Contract,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.IDE.Bookmarks.Marks.Internals.Service,
  Atlas.IDE.Bookmarks.Marks.Internals.QuickService,
  Atlas.IDE.Bookmarks.Marks.Internals.GroupService;

type
  TAtlasMarksAccess = class(TInterfacedObject, IAtlasMarksAccess)
  private
    /// <summary>Benannte Lesezeichen und Listen.</summary>
    FBookmarks: IAtlasBookmarkService;
    /// <summary>Schnelle Lesezeichen.</summary>
    FQuick: IAtlasQuickBookmarkService;
    /// <summary>Lesezeichengruppen.</summary>
    FGroups: IAtlasMarkGroupService;
    /// <summary>Aktueller Text einer Datei (Puffer, sonst Platte) für die Codevorschau (#2560).</summary>
    function TextOf(AFileName: string): string;
  public
    /// <summary>Dienste, an die die Oberfläche ihre Aufrufe richtet.</summary>
    constructor Create(const ABookmarks: IAtlasBookmarkService; const AQuick: IAtlasQuickBookmarkService;
      const AGroups: IAtlasMarkGroupService);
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
  Atlas.IDE.Bookmarks.Marks.Internals.Store,
  Atlas.IDE.Bookmarks.Marks.Internals.Preview;

{ TAtlasMarksAccess }

constructor TAtlasMarksAccess.Create(const ABookmarks: IAtlasBookmarkService;
  const AQuick: IAtlasQuickBookmarkService; const AGroups: IAtlasMarkGroupService);
begin
  inherited Create;
  FBookmarks := ABookmarks;
  FQuick := AQuick;
  FGroups := AGroups;
end;

function TAtlasMarksAccess.TextOf(AFileName: string): string;
begin
  Result := FBookmarks.Lists.TextOf(AFileName);
end;

procedure TAtlasMarksAccess.WindowReady;
begin
  FBookmarks.RefreshWindow('');
end;

procedure TAtlasMarksAccess.OpenBookmark(const AId: string);
var
  mId: string;
begin
  mId := AId;
  TAtlasGuard.Run(TAtlasFeature.Bookmarks,
    procedure
    begin
      FBookmarks.OpenBookmark(FBookmarks.WindowProject, mId);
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
      FBookmarks.RenameBookmark(FBookmarks.WindowProject, mId, mName);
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
      FBookmarks.DeleteBookmark(FBookmarks.WindowProject, mId);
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
      FBookmarks.MoveBookmark(FBookmarks.WindowProject, mId, mBeforeId);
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
      FBookmarks.AssignNumber(FBookmarks.WindowProject, mId, ANumber);
    end);
end;

function TAtlasMarksAccess.Filter(const AMarks: TArray<TAtlasBookmarkView>; const APattern: string): TArray<Integer>;
begin
  Result := TAtlasBookmarks.FilterViews(AMarks, APattern);
end;

procedure TAtlasMarksAccess.ShowWindow;
begin
  FBookmarks.ShowWindow;
end;

procedure TAtlasMarksAccess.MarkDone(const AId: string; ADone: Boolean);
var
  mId: string;
begin
  mId := AId;
  TAtlasGuard.Run(TAtlasFeature.Bookmarks,
    procedure
    begin
      FGroups.MarkDone(mId, ADone);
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
      FGroups.NextOpenIn(mGroup);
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
      FGroups.RemoveDone(mGroup);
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
      FGroups.DeleteGroup(mGroup);
    end);
end;

function TAtlasMarksAccess.PreviewOf(const AId: string): TAtlasCodeSnippet;
begin
  Result := TAtlasCodeSnippet.None;
  if FBookmarks.Running and (FBookmarks.WindowProject <> '') then
  begin
    Result := TAtlasBookmarkPreviews.PreviewOf(FBookmarks.Lists.List(FBookmarks.WindowProject), AId,
      TextOf);
  end;
end;

function TAtlasMarksAccess.Track(const AFileName, AText: string): Boolean;
begin
  Result := FBookmarks.Track(AFileName, AText);
end;

procedure TAtlasMarksAccess.ColumnPainted(APainted: Boolean);
begin
  FBookmarks.ColumnPainted(APainted);
end;

procedure TAtlasMarksAccess.ExpireStatus;
begin
  FBookmarks.ExpireStatus;
end;

procedure TAtlasMarksAccess.ImportIde(const AFileName: string);
begin
  FQuick.ImportIde(AFileName);
end;

function TAtlasMarksAccess.NextNumber(const AFileName: string): Integer;
begin
  Result := FQuick.NextNumber(AFileName);
end;

function TAtlasMarksAccess.ColumnMarksAt(const AFileName: string; ALine: Integer): TArray<TAtlasBookmarkView>;
begin
  Result := FQuick.ColumnMarksAt(AFileName, ALine);
end;

function TAtlasMarksAccess.HasColumnMarks(const AFileName: string): Boolean;
begin
  Result := FQuick.HasColumnMarks(AFileName);
end;

function TAtlasMarksAccess.NumberTargets(const AFileName: string): TArray<string>;
begin
  Result := FQuick.NumberTargets(AFileName);
end;

procedure TAtlasMarksAccess.ColumnClick(const AFileName: string; ALine: Integer);
begin
  FQuick.ColumnClick(AFileName, ALine);
end;

procedure TAtlasMarksAccess.ColumnAssign(const AFileName: string; ALine, ANumber: Integer);
begin
  FQuick.ColumnAssign(AFileName, ALine, ANumber);
end;

procedure TAtlasMarksAccess.ColumnName(const AFileName: string; ALine: Integer);
begin
  FQuick.ColumnName(AFileName, ALine);
end;

procedure TAtlasMarksAccess.ColumnRemove(const AFileName: string; ALine: Integer);
begin
  FQuick.ColumnRemove(AFileName, ALine);
end;

procedure TAtlasMarksAccess.ColumnRemoveFile(const AFileName: string);
begin
  FQuick.ColumnRemoveFile(AFileName);
end;

procedure TAtlasMarksAccess.QuickToggle;
begin
  FQuick.QuickToggle;
end;

end.
