/// <summary>Tooltip und Kontextmenü der Spalte der schnellen Lesezeichen.</summary>
/// <remarks>
/// Tooltip und Kontextmenü der Spalte der schnellen Lesezeichen (#1104), aus
/// Atlas.IDE.Bookmarks.Marks.Hosting.QuickColumn gelöst; die Spalte entscheidet, wann sie
/// erscheinen.
/// - Tooltip: Nummer, Name bzw. Methode und Sprungtaste aller Marker der
///   Zeile; auf freiem Platz der Hinweis auf den Klick (nur mit
///   bookmarks.quick.gutterClick). Mit Codeausschnitt (#2560, bookmarks.hoverPreview)
///   steht der Code der Zeile darunter, der Titel nennt die umgebende Methode.
/// - Menü: „Nummer vergeben ›“ (belegte Nummern mit Ziel), „Namen geben …“,
///   „Lesezeichen entfernen“, „Alle Lesezeichen der Datei entfernen“,
///   „Gehe zu Zeile …“ (Eingabe der Zeilennummer), „Fenster ‚Lesezeichen‘ öffnen“.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Bookmarks.Marks.Hosting.QuickPopups;

interface

uses
  System.Types,
  System.Classes,
  Vcl.Menus,
  Atlas.IDE.Bookmarks.Marks.Contract,
  Atlas.Plugin.Editor.CodeSnippet,
  Atlas.Vcl.Popup.TitledTip;

type
  TAtlasIdeQuickTip = class
  private
    FTip: TAtlasTitledTip;
  public
    /// <summary>Legt den Tooltip an, abgesichert für die schnellen Lesezeichen.</summary>
    constructor Create;
    destructor Destroy; override;
    /// <summary>True, solange der Tooltip zu sehen ist.</summary>
    function IsShown: Boolean;
    /// <summary>Liegt APoint (Bildschirm) im gezeigten Tooltip?</summary>
    function Contains(const APoint: TPoint): Boolean;
    /// <summary>Versteckt den Tooltip, falls er zu sehen ist.</summary>
    procedure Hide;
    /// <summary>Tooltip zu den Markern AMarks bei AAt (Bildschirm); ohne Marker der Hinweis auf den Klick, ohne
    /// bookmarks.quick.gutterClick dann nichts. ACode (darf leer sein) steht mit Markern unter dem Text.</summary>
    procedure Show(const AMarks: TArray<TAtlasBookmarkView>; const ACode: TAtlasCodeSnippet; const AAt: TPoint);
    /// <summary>Text des Tooltips zu den Markern einer Zeile; AJumpKey: Grundtaste für Strg+1 (0 = keine).
    /// </summary>
    class procedure TipText(const AMarks: TArray<TAtlasBookmarkView>; AJumpKey: Word;
      out ATitle, AText: string); static;
  end;

  TAtlasIdeQuickMenu = class
  private const
    cMenuName = 20;
    cMenuRemove = 21;
    cMenuRemoveFile = 22;
    cMenuWindow = 23;
    cMenuGoToLine = 24;
  private
    FBase: TAtlasMarksBase;
    FAccess: IAtlasMarksAccess;
    FMenu: TPopupMenu;
    FFileName: string;
    FLine: Integer;
    /// <summary>Hängt einen Eintrag ACaption mit Befehl ATag unter AParent an.</summary>
    function AddItem(AParent: TMenuItem; const ACaption: string; ATag: Integer): TMenuItem;
    /// <summary>Führt den Befehl des gewählten Menüeintrags abgesichert aus (Nummer, Name, entfernen, Zeile,
    /// Fenster).</summary>
    procedure MenuClick(Sender: TObject);
  public
    /// <summary>ABase: Sprung für „Gehe zu Zeile …“; AAccess: Logik der Lesezeichen.</summary>
    constructor Create(const ABase: TAtlasMarksBase; const AAccess: IAtlasMarksAccess);
    destructor Destroy; override;
    /// <summary>Menü zur Zeile ALine (0-basiert) von AFileName mit den Markern AMarks bei APoint (Bildschirm).
    /// </summary>
    procedure Show(const AFileName: string; ALine: Integer; const AMarks: TArray<TAtlasBookmarkView>;
      const APoint: TPoint);
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Bookmarks.Marks.Hosting.QuickInput,
  Atlas.IDE.Bookmarks.Marks.Hosting.Texts,
  Atlas.IDE.Bookmarks.Marks.Hosting.Dialog,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Theme.Style,
  Atlas.Vcl.Controls.Menus;

{ TAtlasIdeQuickTip }

constructor TAtlasIdeQuickTip.Create;
begin
  inherited Create;
  FTip := TAtlasTitledTip.Create(nil);
  FTip.GuardFeature := TAtlasFeature.QuickBookmarks;
end;

destructor TAtlasIdeQuickTip.Destroy;
begin
  FTip.Free;
  inherited Destroy;
end;

function TAtlasIdeQuickTip.IsShown: Boolean;
begin
  Result := FTip.IsShown;
end;

function TAtlasIdeQuickTip.Contains(const APoint: TPoint): Boolean;
begin
  Result := FTip.IsShown and PtInRect(FTip.BoundsRect, APoint);
end;

procedure TAtlasIdeQuickTip.Hide;
begin
  if FTip.IsShown then
  begin
    FTip.HidePopup;
  end;
end;

procedure TAtlasIdeQuickTip.Show(const AMarks: TArray<TAtlasBookmarkView>; const ACode: TAtlasCodeSnippet;
  const AAt: TPoint);
var
  mTitle, mText: string;
  mJumpKey: Word;
begin
  mJumpKey := 0;
  if TAtlasSettings.Current.QuickBookmarksNumberedKeys then
  begin
    mJumpKey := Word(TAtlasSettings.Current.QuickBookmarkJumpKey);
  end;
  TipText(AMarks, mJumpKey, mTitle, mText);
  if Length(AMarks) = 0 then
  begin
    if not TAtlasSettings.Current.QuickBookmarksGutterClick then
    begin
      Exit;
    end;
    mText := TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.QuickBookmarkTipFree);
  end;
  // Farben und Schrift des IDE-Themas, sonst hell im dunklen Editor.
  TAtlasIdeStyle.Apply(FTip, TRect.Create(AAt, AAt));
  if (Length(AMarks) > 0) and not ACode.IsEmpty then
  begin
    if ACode.Title <> '' then
    begin
      mTitle := mTitle + ' · ' + ACode.Title;
    end;
    FTip.ShowCode(mTitle, mText, ACode, AAt);
    Exit;
  end;
  FTip.ShowNote(mTitle, mText, AAt);
end;

/// <summary>Zeile des Tooltips zu einem Marker: Nummer, Name und Sprungtaste.</summary>
function TipLine(const AMark: TAtlasBookmarkView; AJumpKey: Word): string;
var
  mKey: Word;
begin
  Result := AMark.DisplayName;
  if AMark.Number <= 0 then
  begin
    Exit;
  end;
  Result := IntToStr(AMark.Number) + ' · ' + Result;
  mKey := TAtlasQuickInput.KeyFor(AJumpKey, AMark.Number);
  if mKey <> 0 then
  begin
    Result := Result + ' — ' + TAtlasMarksViewTexts.Fmt(TAtlasMarksViewTextId.QuickBookmarkTipJump,
      [ShortCutToText(TShortCut(mKey))]);
  end;
end;

class procedure TAtlasIdeQuickTip.TipText(const AMarks: TArray<TAtlasBookmarkView>; AJumpKey: Word;
  out ATitle, AText: string);
var
  mLines: TArray<string>;
  mIndex: Integer;
begin
  ATitle := '';
  AText := '';
  if Length(AMarks) = 0 then
  begin
    Exit;
  end;
  if Length(AMarks) > 1 then
  begin
    ATitle := TAtlasMarksViewTexts.Fmt(TAtlasMarksViewTextId.QuickBookmarkTipMore, [Length(AMarks)]);
  end
  else if AMarks[0].Number > 0 then
  begin
    ATitle := TAtlasMarksViewTexts.Fmt(TAtlasMarksViewTextId.QuickBookmarkTipTitle, [AMarks[0].Number]);
  end
  else
  begin
    ATitle := TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.QuickBookmarkTipUnnumbered);
  end;
  SetLength(mLines, Length(AMarks));
  for mIndex := 0 to High(AMarks) do
  begin
    mLines[mIndex] := TipLine(AMarks[mIndex], AJumpKey);
  end;
  AText := string.Join(#10, mLines);
end;

{ TAtlasIdeQuickMenu }

constructor TAtlasIdeQuickMenu.Create(const ABase: TAtlasMarksBase; const AAccess: IAtlasMarksAccess);
begin
  inherited Create;
  FBase := ABase;
  FAccess := AAccess;
  FMenu := TPopupMenu.Create(nil);
end;

destructor TAtlasIdeQuickMenu.Destroy;
begin
  FMenu.Free;
  FBase := Default(TAtlasMarksBase);
  FAccess := nil;
  inherited Destroy;
end;

/// <summary>„Gehe zu Zeile …“: fragt eine Zeile von AFileName (Vorschlag ALine, 0-basiert) und springt hin.</summary>
procedure GoToLine(const AOpen: TAtlasMarksOpen; const AFileName: string; ALine: Integer);
var
  mView: IOTAEditView;
  mLineCount, mTarget: Integer;
begin
  mView := TAtlasEditorBuffer.TopView;
  if (mView = nil) or (mView.Buffer = nil) or not TPathKeys.Same(mView.Buffer.FileName, AFileName) then
  begin
    Exit;
  end;
  mLineCount := mView.Buffer.GetLinesInBuffer;
  if (mLineCount > 0) and Assigned(AOpen) and TAtlasBookmarkDialog.ExecuteLine(ALine, mLineCount, mTarget) then
  begin
    // Wie die Sprünge zu Lesezeichen: der Navigationsverlauf (#504) nimmt ihn auf.
    AOpen(AFileName, mTarget);
  end;
end;

function TAtlasIdeQuickMenu.AddItem(AParent: TMenuItem; const ACaption: string; ATag: Integer): TMenuItem;
begin
  Result := TAtlasMenus.Add(FMenu, AParent, ACaption, ATag, MenuClick);
end;

procedure TAtlasIdeQuickMenu.MenuClick(Sender: TObject);
var
  mCommand, mLine: Integer;
  mFileName: string;
  mAccess: IAtlasMarksAccess;
  mOpen: TAtlasMarksOpen;
begin
  mCommand := TMenuItem(Sender).Tag;
  mFileName := FFileName;
  mLine := FLine;
  mAccess := FAccess;
  mOpen := FBase.Open;
  TAtlasGuard.Run(TAtlasFeature.QuickBookmarks,
    procedure
    begin
      case mCommand of
        1..cMaxBookmarkNumber:
          mAccess.ColumnAssign(mFileName, mLine, mCommand);
        cMenuName:
          mAccess.ColumnName(mFileName, mLine);
        cMenuRemove:
          mAccess.ColumnRemove(mFileName, mLine);
        cMenuRemoveFile:
          mAccess.ColumnRemoveFile(mFileName);
        cMenuGoToLine:
          GoToLine(mOpen, mFileName, mLine);
        cMenuWindow:
          mAccess.ShowWindow;
      end;
    end);
end;

procedure TAtlasIdeQuickMenu.Show(const AFileName: string; ALine: Integer; const AMarks: TArray<TAtlasBookmarkView>;
  const APoint: TPoint);
var
  mNumbers, mItem: TMenuItem;
  mTargets: TArray<string>;
  mNumber, mCurrent: Integer;
begin
  FMenu.Items.Clear;
  FFileName := AFileName;
  FLine := ALine;
  mCurrent := 0;
  if Length(AMarks) > 0 then
  begin
    mCurrent := AMarks[0].Number;
  end;
  mTargets := FAccess.NumberTargets(AFileName);
  mNumbers := AddItem(FMenu.Items, TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.QuickBookmarkMenuNumber), 0);
  mNumbers.OnClick := nil;
  for mNumber := 1 to cMaxBookmarkNumber do
  begin
    // Belegte Nummern zeigen ihr Ziel; die eigene ist abgehakt (Klick nimmt sie weg).
    if (mNumber < Length(mTargets)) and (mTargets[mNumber] <> '') and (mNumber <> mCurrent) then
    begin
      mItem := AddItem(mNumbers, TAtlasMarksViewTexts.Fmt(TAtlasMarksViewTextId.QuickBookmarkMenuNumberUsed,
        [mNumber, mTargets[mNumber]]), mNumber);
    end
    else
    begin
      mItem := AddItem(mNumbers, '&' + IntToStr(mNumber), mNumber);
    end;
    mItem.Checked := mNumber = mCurrent;
  end;
  AddItem(FMenu.Items, TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.QuickBookmarkMenuName), cMenuName);
  mItem := AddItem(FMenu.Items, TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.QuickBookmarkMenuRemove),
    cMenuRemove);
  mItem.Enabled := Length(AMarks) > 0;
  mItem := AddItem(FMenu.Items, TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.QuickBookmarkMenuRemoveFile),
    cMenuRemoveFile);
  mItem.Enabled := FAccess.HasColumnMarks(AFileName);
  AddItem(FMenu.Items, '-', -1).OnClick := nil;
  AddItem(FMenu.Items, TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.QuickBookmarkMenuGoToLine), cMenuGoToLine);
  AddItem(FMenu.Items, TAtlasMarksViewTexts.Text(TAtlasMarksViewTextId.QuickBookmarkMenuWindow), cMenuWindow);
  FMenu.Popup(APoint.X, APoint.Y);
end;

end.
