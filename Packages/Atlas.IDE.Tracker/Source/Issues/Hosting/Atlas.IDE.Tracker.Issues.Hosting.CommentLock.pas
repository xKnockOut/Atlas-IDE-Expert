/// <summary>Sperrt das Kommentarfeld eines Dialogs, solange das Recht „Kommentieren“ fehlt.</summary>
/// <remarks>
/// Kommentarfeld ohne Recht (#2437) in „… beenden“ und „… prüfen“: Das Feld lässt sich nur lesen, seine Schrift ist
/// grau, vor der Beschriftung steht ein Schloss, und der Grund erscheint als Tooltip.
/// - Nur lesen statt Enabled := False: Getippter Text lässt sich noch markieren und kopieren, Strg+Enter und Esc
///   erreichen den Dialog weiter, und der Fokus bleibt gültig.
/// - Der Text bleibt stehen; ob er hinausgeht, entscheidet der Dialog. „Textbaustein“ ist solange weg, weil er
///   nichts einfügen könnte.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.CommentLock;

interface

uses
  System.Classes,
  Vcl.StdCtrls,
  Atlas.IDE.Tracker.Issues.Hosting.CommentEditor;

type
  /// <summary>Sperre eines Kommentarfelds samt Beschriftung; gehört dem Dialog.</summary>
  TAtlasCommentLock = class(TComponent)
  strict private
    /// <summary>Das Kommentarfeld.</summary>
    FEditor: TAtlasCommentEditor;
    /// <summary>Seine Beschriftung.</summary>
    FLabel: TLabel;
    /// <summary>Beschriftung ohne Schloss.</summary>
    FCaption: string;
    /// <summary>Grund der Sperre; '' = frei.</summary>
    FReason: string;
  public
    /// <summary>Für AEditor mit der Beschriftung ALabel; AOwner ist der Dialog.</summary>
    constructor CreateLock(AOwner: TComponent; AEditor: TAtlasCommentEditor; ALabel: TLabel);
    /// <summary>AReason sperrt mit Grund; ohne gilt AOpen (False: nur lesen, etwa während des Sendens). Auch nach
    /// dem Binden des Felds rufen: Das setzt dessen Hinweis neu.</summary>
    procedure Apply(AOpen: Boolean; const AReason: string);
  end;

implementation

uses
  Vcl.Graphics,
  Atlas.Vcl.Controls.ControlLocks,
  Atlas.Vcl.Theme.Service,
  Atlas.IDE.Tracker.Issues.Hosting.Texts;

{ TAtlasCommentLock }

constructor TAtlasCommentLock.CreateLock(AOwner: TComponent; AEditor: TAtlasCommentEditor; ALabel: TLabel);
begin
  inherited Create(AOwner);
  FEditor := AEditor;
  FLabel := ALabel;
  FCaption := ALabel.Caption;
end;

procedure TAtlasCommentLock.Apply(AOpen: Boolean; const AReason: string);
begin
  FEditor.Memo.ReadOnly := not AOpen or (AReason <> '');
  // Das einfache Feld (issues.commentEditor aus) hat keinen eigenen Hinweis.
  FEditor.Memo.ShowHint := (AReason <> '') or FEditor.Enhanced;
  if AReason = FReason then
  begin
    Exit;
  end;
  FReason := AReason;
  FLabel.Caption := TAtlasControlLocks.LockedCaption(FCaption, AReason);
  FLabel.Hint := AReason;
  FLabel.ShowHint := AReason <> '';
  FEditor.Suggest.Hide;
  FEditor.Parts.SnippetButton.Visible := AReason = '';
  if AReason <> '' then
  begin
    FEditor.Memo.Hint := AReason;
    TAtlasUiTheme.UseFontColor(FEditor.Memo, clGrayText);
  end
  else
  begin
    FEditor.Memo.Hint := TAtlasWorkflowStrings.Text(TAtlasWorkflowTextId.CommentEditorHint);
    TAtlasUiTheme.UseFontColor(FEditor.Memo, clDefault);
  end;
end;

end.
