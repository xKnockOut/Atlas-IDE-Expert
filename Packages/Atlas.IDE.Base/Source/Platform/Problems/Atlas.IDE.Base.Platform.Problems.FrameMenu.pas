/// <summary>Fenster „Atlas-Prüfung“: Kontextmenü der Liste und Aktionen auf den markierten Befunden.</summary>
/// <remarks>
/// Fenster „Atlas-Prüfung“: Kontextmenü der Liste und Aktionen auf markierten Befunden. Gehe zu, Schnellkorrektur,
/// „Alle sicheren Treffer von &lt;Regel&gt; korrigieren …“ (#1352, OnFixAll; nur mit CanFixAll, fix.bulk; bei einer
/// Compilermeldung mit sicherer Korrektur auch ohne, #2631) und „Sichere Korrektur anwenden …“ (#2631, OnFixSafe),
/// „Für diese Zeile unterdrücken“, „Regel einstellen…“, „Regel abschalten“, „Fehlalarm melden …“ (#2604), „Regel
/// erklären“, Kopieren, „Als Auftrag für KI-Assistenten kopieren“ (#2570, OnCopyPrompt, auch mehrere; Text vom
/// Server in die Zwischenablage), Spalten, Sortierung zurücksetzen. Aufbau, Leiste und Tasten stehen in
/// Atlas.IDE.Base.Platform.Problems.Frame.</remarks>
unit Atlas.IDE.Base.Platform.Problems.FrameMenu;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Menus,
  Atlas.Plugin.Problems.Findings,
  Atlas.IDE.Base.Platform.Problems.FrameList,
  Atlas.IDE.Base.Platform.Problems.FrameBar;

type

  /// <summary>Kontextmenü und Aktionen auf markierten Befunden.</summary>
  TAtlasProblemsFrameMenu = class(TAtlasProblemsFrameBar)
  private
    FOpenItem: TMenuItem;
    FFixItem: TMenuItem;
    FFixAllItem: TMenuItem;
    FFixSafeItem: TMenuItem;
    FSuppressItem: TMenuItem;
    FConfigureItem: TMenuItem;
    FDisableItem: TMenuItem;
    FFalseAlarmItem: TMenuItem;
    FExplainItem: TMenuItem;
    FIssueItem: TMenuItem;
    FCopyItem: TMenuItem;
    FPromptItem: TMenuItem;
    FResetSortItem: TMenuItem;
    /// <summary>Nummern der markierten Zeilen.</summary>
    function SelectedRows: TArray<Integer>;
    /// <summary>Befund unter dem Cursor; False auf Gruppen- und Trennzeilen.</summary>
    function Current(out AFinding: TAtlasFinding): Boolean;
    /// <summary>True für Befunde von Regeln; Compilermeldungen lassen sich nicht einstellen oder
    /// unterdrücken.</summary>
    class function IsRule(const AFinding: TAtlasFinding): Boolean; static;
    /// <summary>Einträge der Regel-Aktionen nach CanRuleActions zeigen und freigeben.</summary>
    procedure ShowRuleActions(ACanSuppress, ARule: Boolean);
    /// <summary>Menü öffnet sich: Einträge nach dem Befund unter dem Cursor zeigen und freigeben.</summary>
    procedure MenuPopup(Sender: TObject);
    /// <summary>Gehe zu.</summary>
    procedure OpenClick(Sender: TObject);
    /// <summary>Schnellkorrektur.</summary>
    procedure FixClick(Sender: TObject);
    /// <summary>Alle sicheren Treffer der Regel korrigieren.</summary>
    procedure FixAllClick(Sender: TObject);
    /// <summary>Sichere Korrektur der Compilermeldung anwenden.</summary>
    procedure FixSafeClick(Sender: TObject);
    /// <summary>Für diese Zeile unterdrücken.</summary>
    procedure SuppressClick(Sender: TObject);
    /// <summary>Regel einstellen.</summary>
    procedure ConfigureClick(Sender: TObject);
    /// <summary>Regel abschalten.</summary>
    procedure DisableClick(Sender: TObject);
    /// <summary>Fehlalarm melden.</summary>
    procedure FalseAlarmClick(Sender: TObject);
    /// <summary>Regel erklären.</summary>
    procedure ExplainClick(Sender: TObject);
    /// <summary>Issue zu den markierten Befunden anlegen.</summary>
    procedure IssueClick(Sender: TObject);
    /// <summary>Markierte Befunde kopieren.</summary>
    procedure CopyClick(Sender: TObject);
    /// <summary>Prompt zu den markierten Befunden kopieren.</summary>
    procedure PromptClick(Sender: TObject);
    /// <summary>Eigene Sortierung zurücksetzen.</summary>
    procedure ResetSortClick(Sender: TObject);
  protected
    /// <summary>Ruft AEvent mit dem Befund unter dem Cursor.</summary>
    procedure Fire(const AEvent: TAtlasFindingEvent);
    /// <summary>Springt zur Zeile AIndex: zum Befund, bei einer Unterzeile (#2569) zu ihrer Stelle, auch in einer
    /// anderen Unit. Nichts bei Gruppen- und Trennzeilen und bei einer Stelle ohne Datei.</summary>
    procedure OpenRow(AIndex: Integer);
    /// <summary>Springt zur gewählten Zeile (OpenRow).</summary>
    procedure FireOpen;
    /// <summary>Kontextmenü der Liste anlegen.</summary>
    procedure BuildMenu;
  public
    /// <summary>Kopiert die markierten Befunde als Text in die Zwischenablage.</summary>
    procedure CopySelection;
    /// <summary>Markierte Befunde ohne Gruppen- und Trennzeilen, in Anzeigereihenfolge.</summary>
    function SelectedFindings: TArray<TAtlasFinding>;
  end;

implementation

uses
  Winapi.Windows,
  System.JSON,
  Vcl.ComCtrls,
  Vcl.Clipbrd,
  Atlas.Plugin.Problems.Explanation,
  Atlas.Plugin.Problems.Prompt,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Base.Platform.Problems.Texts;

const
  /// <summary>Platzhalter für die Regel in „Alle sicheren Treffer …“. Mit Typ: Ein einzelnes Zeichen ohne Typ käme
  /// bei Fmt als AnsiChar an, aus „…“ würde ein Steuerzeichen.</summary>
  cNoRule: string = '…';

/// <summary>Text der Antwort auf atlas.server.findingsPrompt in die Zwischenablage (#2570).</summary>
function CopyPromptAnswer(AAnswer: TJSONValue): Boolean;
var
  mText: string;
begin
  mText := TAtlasFindingsPrompt.TextOf(AAnswer);
  Result := mText <> '';
  if Result then
  begin
    Clipboard.AsText := mText;
  end;
end;

{ TAtlasProblemsFrameMenu }

function TAtlasProblemsFrameMenu.SelectedRows: TArray<Integer>;
var
  mItem: TListItem;
begin
  Result := nil;
  mItem := FList.Selected;
  while mItem <> nil do
  begin
    Result := Result + [mItem.Index];
    mItem := FList.GetNextItem(mItem, sdAll, [isSelected]);
  end;
end;

function TAtlasProblemsFrameMenu.Current(out AFinding: TAtlasFinding): Boolean;
var
  mRow: TAtlasFindingRow;
begin
  Result := RowAt(FList.ItemIndex, mRow) and not mRow.IsGroup and not mRow.IsSection;
  if Result then
  begin
    AFinding := FView.Finding(mRow.Finding);
  end
  else
  begin
    AFinding := Default(TAtlasFinding);
  end;
end;

class function TAtlasProblemsFrameMenu.IsRule(const AFinding: TAtlasFinding): Boolean;
begin
  // Regeln von Atlas lassen sich einstellen und unterdrücken; Compilermeldungen nicht.
  Result := (AFinding.Category <> TAtlasFindingCategory.Compiler) and (AFinding.Rule <> '');
end;

procedure TAtlasProblemsFrameMenu.ShowRuleActions(ACanSuppress, ARule: Boolean);
var
  mVisible: Boolean;
begin
  mVisible := Assigned(FCanRuleActions) and FCanRuleActions();
  FSuppressItem.Visible := mVisible and Assigned(FOnSuppress);
  FConfigureItem.Visible := mVisible and Assigned(FOnConfigure);
  FDisableItem.Visible := mVisible and Assigned(FOnDisable);
  FSuppressItem.Enabled := ACanSuppress;
  FConfigureItem.Enabled := ARule;
  FDisableItem.Enabled := ARule;
  // „Fehlalarm melden …“ (#2604) meldet einen Regelbefund; Syntaxfehler (CanSuppress False) sind keine Fehlalarme.
  FFalseAlarmItem.Visible := Assigned(FOnReportFalseAlarm) and Assigned(FCanReportFalseAlarm) and
    FCanReportFalseAlarm();
  FFalseAlarmItem.Enabled := ACanSuppress;
end;

procedure TAtlasProblemsFrameMenu.Fire(const AEvent: TAtlasFindingEvent);
var
  mFinding: TAtlasFinding;
begin
  if Assigned(AEvent) and Current(mFinding) then
  begin
    AEvent(mFinding);
  end;
end;

procedure TAtlasProblemsFrameMenu.OpenRow(AIndex: Integer);
var
  mRow: TAtlasFindingRow;
  mPlace: TAtlasFinding;
begin
  if not Assigned(FOnOpen) or not RowAt(AIndex, mRow) or mRow.IsGroup or mRow.IsSection then
  begin
    Exit;
  end;
  if not mRow.IsRelated then
  begin
    FOnOpen(FView.Finding(mRow.Finding));
  end
  else if FView.RelatedPlaceOf(mRow, mPlace) then
  begin
    FOnOpen(mPlace);
  end;
end;

procedure TAtlasProblemsFrameMenu.FireOpen;
begin
  OpenRow(FList.ItemIndex);
end;

procedure TAtlasProblemsFrameMenu.MenuPopup(Sender: TObject);
var
  mFinding: TAtlasFinding;
  mHas, mRule, mSafe: Boolean;
  mCount: Integer;
begin
  mHas := Current(mFinding);
  mRule := mHas and IsRule(mFinding);
  // Sichere Compilerkorrektur (#2631): die Meldung selbst und alle mit derselben Nummer in der Liste.
  mSafe := mHas and Assigned(FSafeFix) and FSafeFix(mFinding);
  FOpenItem.Enabled := mHas;
  if mHas and (mFinding.Problem.FixTitle <> '') then
  begin
    FFixItem.Caption := TAtlasProblemsStrings.Fmt(TAtlasProblemsTextId.ProblemsMenuFix, [mFinding.Problem.FixTitle]);
  end
  else
  begin
    FFixItem.Caption := TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsMenuFixNone);
  end;
  FFixItem.Enabled := mHas and (mFinding.Problem.FixTitle <> '');
  FFixSafeItem.Visible := Assigned(FOnFixSafe) and Assigned(FSafeFix);
  FFixSafeItem.Enabled := mSafe;
  // Sammelkorrektur (#1352): je Regel; welche Treffer sicher sind, entscheidet der Server. Bei einer Compilermeldung
  // mit sicherer Korrektur gilt sie für die Meldungen derselben Nummer (#2631).
  FFixAllItem.Visible := (Assigned(FOnFixAll) and Assigned(FCanFixAll) and FCanFixAll()) or (mSafe and
    Assigned(FOnFixAll));
  FFixAllItem.Enabled := mRule or mSafe;
  if mRule or mSafe then
  begin
    FFixAllItem.Caption := TAtlasProblemsStrings.Fmt(TAtlasProblemsTextId.ProblemsMenuFixAll, [mFinding.Rule]);
  end
  else
  begin
    FFixAllItem.Caption := TAtlasProblemsStrings.Fmt(TAtlasProblemsTextId.ProblemsMenuFixAll, [cNoRule]);
  end;
  // Regel-Aktionen liefert das Modul Prüfregeln (#1755); Syntaxfehler (#1022) lassen sich nicht per Kommentar
  // unterdrücken.
  ShowRuleActions(mRule and mFinding.Problem.CanSuppress, mRule);
  // Compilermeldungen mit Nummer erklärt der Katalog ebenfalls (#54).
  FExplainItem.Enabled := mRule or (mHas and (TAtlasRuleExplanation.MessageCode(mFinding.Problem) <> ''));
  if mRule or not FExplainItem.Enabled then
  begin
    FExplainItem.Caption := TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsMenuExplain);
  end
  else
  begin
    FExplainItem.Caption := TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsMenuExplainMessage);
  end;
  // Issue anlegen (#1268): auch für Compilermeldungen; mehrere markierte ergeben ein Issue mit Liste.
  mCount := Length(SelectedFindings);
  FIssueItem.Visible := Assigned(FOnCreateIssue) and Assigned(FCanCreateIssue) and FCanCreateIssue();
  FIssueItem.Enabled := mCount > 0;
  if mCount > 1 then
  begin
    FIssueItem.Caption := TAtlasProblemsStrings.Fmt(TAtlasProblemsTextId.ProblemsMenuCreateIssueMany, [mCount]);
  end
  else
  begin
    FIssueItem.Caption := TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsMenuCreateIssue);
  end;
  FCopyItem.Enabled := Length(SelectedRows) > 0;
  // Auftrag für KI-Assistenten (#2570): einer oder mehrere markierte Befunde, Text vom Server.
  FPromptItem.Visible := Assigned(FOnCopyPrompt);
  FPromptItem.Enabled := mCount > 0;
  FResetSortItem.Enabled := FView.SortCustom;
end;

procedure TAtlasProblemsFrameMenu.OpenClick(Sender: TObject);
begin
  FireOpen;
end;

procedure TAtlasProblemsFrameMenu.FixClick(Sender: TObject);
begin
  Fire(FOnFix);
end;

procedure TAtlasProblemsFrameMenu.FixAllClick(Sender: TObject);
begin
  Fire(FOnFixAll);
end;

procedure TAtlasProblemsFrameMenu.FixSafeClick(Sender: TObject);
begin
  Fire(FOnFixSafe);
end;

procedure TAtlasProblemsFrameMenu.SuppressClick(Sender: TObject);
begin
  Fire(FOnSuppress);
end;

procedure TAtlasProblemsFrameMenu.ConfigureClick(Sender: TObject);
begin
  Fire(FOnConfigure);
end;

procedure TAtlasProblemsFrameMenu.DisableClick(Sender: TObject);
begin
  Fire(FOnDisable);
end;

procedure TAtlasProblemsFrameMenu.FalseAlarmClick(Sender: TObject);
begin
  Fire(FOnReportFalseAlarm);
end;

procedure TAtlasProblemsFrameMenu.ExplainClick(Sender: TObject);
begin
  Fire(FOnExplain);
end;

procedure TAtlasProblemsFrameMenu.IssueClick(Sender: TObject);
var
  mFindings: TArray<TAtlasFinding>;
begin
  mFindings := SelectedFindings;
  if Assigned(FOnCreateIssue) and (Length(mFindings) > 0) then
  begin
    FOnCreateIssue(mFindings);
  end;
end;

procedure TAtlasProblemsFrameMenu.CopyClick(Sender: TObject);
begin
  CopySelection;
end;

procedure TAtlasProblemsFrameMenu.PromptClick(Sender: TObject);
var
  mFindings: TArray<TAtlasFinding>;
begin
  mFindings := SelectedFindings;
  if Assigned(FOnCopyPrompt) and (Length(mFindings) > 0) then
  begin
    FOnCopyPrompt(TAtlasFindingsPrompt.cCommand, TAtlasFindingsPrompt.Arguments(mFindings), Length(mFindings),
      CopyPromptAnswer);
  end;
end;

procedure TAtlasProblemsFrameMenu.ResetSortClick(Sender: TObject);
begin
  FView.ResetSort;
  Refill;
end;

procedure TAtlasProblemsFrameMenu.BuildMenu;
begin
  FMenu := TPopupMenu.Create(Self);
  FMenu.OnPopup := MenuPopup;
  FOpenItem := AddMenuItem(nil, TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsMenuOpen), OpenClick);
  FOpenItem.Default := True;
  FFixItem := AddMenuItem(nil, TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsMenuFixNone), FixClick);
  FFixItem.ShortCut := ShortCut(VK_RETURN, [ssAlt]);
  FFixAllItem := AddMenuItem(nil, TAtlasProblemsStrings.Fmt(TAtlasProblemsTextId.ProblemsMenuFixAll, [cNoRule]),
    FixAllClick);
  FFixAllItem.Visible := False;
  FFixSafeItem := AddMenuItem(nil, TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsMenuFixSafe),
    FixSafeClick);
  FFixSafeItem.Visible := False;
  FSuppressItem := AddMenuItem(nil, TAtlasStrings.Text(TAtlasTextId.ProblemsMenuSuppress), SuppressClick);
  FMenu.Items.Add(NewLine);
  FConfigureItem := AddMenuItem(nil, TAtlasStrings.Text(TAtlasTextId.ProblemsMenuConfigure), ConfigureClick);
  FDisableItem := AddMenuItem(nil, TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsMenuDisable), DisableClick);
  FFalseAlarmItem := AddMenuItem(nil, TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsMenuFalseAlarm),
    FalseAlarmClick);
  FFalseAlarmItem.Visible := False;
  FExplainItem := AddMenuItem(nil, TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsMenuExplain), ExplainClick);
  FIssueItem := AddMenuItem(nil, TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsMenuCreateIssue), IssueClick);
  FIssueItem.Visible := False;
  FMenu.Items.Add(NewLine);
  FCopyItem := AddMenuItem(nil, TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsMenuCopy), CopyClick);
  FCopyItem.ShortCut := ShortCut(Ord('C'), [ssCtrl]);
  FPromptItem := AddMenuItem(nil, TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsMenuCopyPrompt),
    PromptClick);
  FPromptItem.Visible := False;
  FColumnsItem := AddMenuItem(nil, TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsMenuColumns), nil);
  FResetSortItem := AddMenuItem(nil, TAtlasProblemsStrings.Text(TAtlasProblemsTextId.ProblemsMenuResetSort),
    ResetSortClick);
end;

procedure TAtlasProblemsFrameMenu.CopySelection;
var
  mText: string;
begin
  mText := TAtlasFindings.AsText(FView.FindingsOfRows(SelectedRows));
  if mText <> '' then
  begin
    Clipboard.AsText := mText;
  end;
end;

function TAtlasProblemsFrameMenu.SelectedFindings: TArray<TAtlasFinding>;
begin
  Result := FView.FindingsOfRows(SelectedRows);
end;

end.
