/// <summary>Hinweis „Widerspruch mit einer Einstellung“ im Regel-Editor, reine VCL.</summary>
/// <remarks>
/// Hinweis „Widerspruch mit einer Einstellung“ im Regel-Editor (#2612), reine VCL: ein Rahmen unter der Beschreibung
/// der Regel mit dem Widerspruch (Option der Regel, Einstellung des Editors, was daraus folgt) und zwei Knöpfen:
/// „&lt;Option&gt; = &lt;Wert&gt; setzen“ gleicht die Option an (OnSetValue), „Ignorieren“ merkt sich die Entscheidung
/// (OnIgnore,
/// je Einstellungsdatei). PresentRule fragt den Finder nach dem Widerspruch einer Regel und zeigt ihn bzw. blendet den
/// Hinweis aus. Der Editor kennt weder die Tabelle der Widersprüche noch die Einstellungen: Er bekommt den
/// Widerspruch von seinem Besitzer.</remarks>
unit Atlas.IDE.Rules.RuleEditor.Hosting.Conflict;

interface

uses
  System.Classes,
  System.SysUtils,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.IDE.Rules.RuleEditor.Contract;

type
  TAtlasRuleConflictEvent = procedure(Sender: TObject; const AConflict: TAtlasRuleConflict) of object;

  TAtlasRulesConflictBar = class(TCustomPanel)
  private
    FConflict: TAtlasRuleConflict;
    FTitle: TLabel;
    FRuleLine: TLabel;
    FSettingLine: TLabel;
    FConsequence: TLabel;
    FButtons: TPanel;
    FSetButton: TButton;
    FIgnoreButton: TButton;
    FOnSetValue: TAtlasRuleConflictEvent;
    FOnIgnore: TAtlasRuleConflictEvent;
    FFinder: TAtlasRuleConflictFinder;
    FOnVisibleChanged: TProc;
    /// <summary>Beschriftung in AParent mit der Ausrichtung AAlign anlegen.</summary>
    function AddLine(AParent: TWinControl; AAlign: TAlign): TLabel;
    /// <summary>Knopf mit ACaption und AClick rechts in der Knopfzeile anlegen.</summary>
    function AddButton(const ACaption: string; AClick: TNotifyEvent): TButton;
    /// <summary>Beschriftungen und Knöpfe aus dem Widerspruch setzen.</summary>
    procedure ShowConflict;
    /// <summary>Knopf „Setzen“: Option an die Einstellung angleichen lassen.</summary>
    procedure SetClick(Sender: TObject);
    /// <summary>Knopf „Ignorieren“: Entscheidung melden und den Hinweis verbergen.</summary>
    procedure IgnoreClick(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Zeigt AConflict; ohne Widerspruch (Present False) ist der Hinweis ausgeblendet.</summary>
    procedure Present(const AConflict: TAtlasRuleConflict);
    /// <summary>Zeigt den Widerspruch, den Finder für die Regel ARuleId meldet (APresent False: keine Regel markiert,
    /// ohne Finder gibt es keinen Hinweis).</summary>
    procedure PresentRule(const ARuleId: string; APresent: Boolean);
    /// <summary>Angezeigter Widerspruch.</summary>
    property Conflict: TAtlasRuleConflict read FConflict;
    /// <summary>Überschrift.</summary>
    property TitleLabel: TLabel read FTitle;
    /// <summary>Zeile mit Option und Wert der Regel.</summary>
    property RuleLine: TLabel read FRuleLine;
    /// <summary>Zeile mit Einstellung und ihrem Wert.</summary>
    property SettingLine: TLabel read FSettingLine;
    /// <summary>Was aus dem Widerspruch folgt.</summary>
    property ConsequenceLabel: TLabel read FConsequence;
    /// <summary>Knopf „Setzen“.</summary>
    property SetButton: TButton read FSetButton;
    /// <summary>Knopf „Ignorieren“.</summary>
    property IgnoreButton: TButton read FIgnoreButton;
    /// <summary>„… setzen“ geklickt: Die Option der Regel soll den Wert der Einstellung bekommen.</summary>
    property OnSetValue: TAtlasRuleConflictEvent read FOnSetValue write FOnSetValue;
    /// <summary>„Ignorieren“ geklickt: Der Widerspruch gilt für diese Datei nicht mehr.</summary>
    property OnIgnore: TAtlasRuleConflictEvent read FOnIgnore write FOnIgnore;
    /// <summary>Der Hinweis wurde ein- oder ausgeblendet: Der Besitzer richtet seine Zeilen neu aus.</summary>
    property OnVisibleChanged: TProc read FOnVisibleChanged write FOnVisibleChanged;
    /// <summary>Meldet den Widerspruch einer Regel; der Besitzer kennt Tabelle und Einstellungen.</summary>
    property Finder: TAtlasRuleConflictFinder read FFinder write FFinder;
  end;

implementation

uses
  System.UITypes,
  Vcl.Graphics,
  Atlas.Vcl.Controls.WrapLabel,
  Atlas.IDE.Rules.RuleEditor.Hosting.Texts;

const
  cGap = 6;
  cButtonHeight = 26;
  cButtonWidth = 190;
  cIgnoreWidth = 100;
  /// <summary>Rahmenfarbe des Hinweises (Warnton).</summary>
  cWarnColor = $000080C0;

{ TAtlasRulesConflictBar }

constructor TAtlasRulesConflictBar.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  ShowCaption := False;
  AutoSize := True;
  Padding.SetBounds(ScaleValue(cGap), ScaleValue(cGap), ScaleValue(cGap), ScaleValue(cGap));
  FTitle := AddLine(Self, alTop);
  FTitle.Font.Style := [fsBold];
  FTitle.Font.Color := cWarnColor;
  FRuleLine := AddLine(Self, alTop);
  FSettingLine := AddLine(Self, alTop);
  FConsequence := TAtlasWrapLabel.Create(Self);
  FConsequence.Parent := Self;
  FConsequence.Align := alTop;
  FButtons := TPanel.Create(Self);
  FButtons.Parent := Self;
  FButtons.Align := alTop;
  FButtons.BevelOuter := bvNone;
  FButtons.ShowCaption := False;
  FButtons.Caption := '';
  FButtons.Height := FButtons.ScaleValue(cButtonHeight);
  FButtons.AlignWithMargins := True;
  FButtons.Margins.Top := ScaleValue(cGap);
  FIgnoreButton := AddButton(TAtlasRulesEditorStrings.Text(TAtlasRulesEditorTextId.RulesConflictIgnore), IgnoreClick);
  FIgnoreButton.Width := FIgnoreButton.ScaleValue(cIgnoreWidth);
  FSetButton := AddButton('', SetClick);
  FSetButton.Width := FSetButton.ScaleValue(cButtonWidth);
  Visible := False;
end;

function TAtlasRulesConflictBar.AddLine(AParent: TWinControl; AAlign: TAlign): TLabel;
begin
  Result := TLabel.Create(Self);
  Result.Parent := AParent;
  Result.Align := AAlign;
  Result.ShowAccelChar := False;
end;

function TAtlasRulesConflictBar.AddButton(const ACaption: string; AClick: TNotifyEvent): TButton;
begin
  Result := TButton.Create(Self);
  Result.Parent := FButtons;
  Result.Align := alRight;
  Result.AlignWithMargins := True;
  Result.Margins.Left := ScaleValue(cGap);
  Result.Caption := ACaption;
  Result.OnClick := AClick;
end;

procedure TAtlasRulesConflictBar.Present(const AConflict: TAtlasRuleConflict);
var
  mWasVisible: Boolean;
begin
  FConflict := AConflict;
  mWasVisible := Visible;
  Visible := AConflict.Present;
  if AConflict.Present then
  begin
    ShowConflict;
  end;
  if (Visible <> mWasVisible) and Assigned(FOnVisibleChanged) then
  begin
    FOnVisibleChanged();
  end;
end;

procedure TAtlasRulesConflictBar.PresentRule(const ARuleId: string; APresent: Boolean);
begin
  if APresent and Assigned(FFinder) then
  begin
    Present(FFinder(ARuleId));
  end
  else
  begin
    Present(Default(TAtlasRuleConflict));
  end;
end;

procedure TAtlasRulesConflictBar.ShowConflict;
begin
  FTitle.Caption := TAtlasRulesEditorStrings.Text(TAtlasRulesEditorTextId.RulesConflictTitle);
  FRuleLine.Caption := TAtlasRulesEditorStrings.Fmt(TAtlasRulesEditorTextId.RulesConflictRule,
    [FConflict.Option, FConflict.RuleValue]);
  FSettingLine.Caption := TAtlasRulesEditorStrings.Fmt(TAtlasRulesEditorTextId.RulesConflictSetting,
    [FConflict.SettingCaption, FConflict.SettingValue]);
  FConsequence.Caption := FConflict.Consequence;
  FSetButton.Caption := TAtlasRulesEditorStrings.Fmt(TAtlasRulesEditorTextId.RulesConflictSet,
    [FConflict.Option, FConflict.SuggestedText]);
  FIgnoreButton.Caption := TAtlasRulesEditorStrings.Text(TAtlasRulesEditorTextId.RulesConflictIgnore);
end;

procedure TAtlasRulesConflictBar.SetClick(Sender: TObject);
begin
  if Assigned(FOnSetValue) and FConflict.Present then
  begin
    FOnSetValue(Self, FConflict);
  end;
end;

procedure TAtlasRulesConflictBar.IgnoreClick(Sender: TObject);
begin
  if Assigned(FOnIgnore) and FConflict.Present then
  begin
    FOnIgnore(Self, FConflict);
  end;
  Present(Default(TAtlasRuleConflict));
end;

end.
