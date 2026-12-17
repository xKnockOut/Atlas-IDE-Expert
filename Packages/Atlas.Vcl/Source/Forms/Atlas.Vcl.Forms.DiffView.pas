/// <summary>Kleines Fenster mit dem Unterschied einer Atlas-Änderung (#721) als Zeilen vorher und nachher in fester
/// Schrift.</summary>
/// <remarks>
/// Unterschied einer Atlas-Änderung (#721) aus der Liste „Atlas-Änderungen“:
/// ein kleines Fenster mit den Zeilen vorher („- “) und nachher („+ “) in
/// fester Schrift, Esc oder „Schließen“ beendet es. Der Text kommt vom
/// Aufrufer (TAtlasUndoMessages.DiffLines).</remarks>
unit Atlas.Vcl.Forms.DiffView;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.Vcl.Forms.Dialog;

type
  TAtlasUndoDiffView = class(TAtlasDialog)
  private
    FLines: TMemo;
    FClose: TButton;
  public
    /// <summary>Baut das Fenster mit Titel ATitle und den Zeilen ALines („- “ vorher, „+ “ nachher) in fester Schrift,
    /// mittig auf dem Bildschirm; zeigt es nicht.</summary>
    constructor CreateView(AOwner: TComponent; const ATitle: string; const ALines: TArray<string>);
    /// <summary>Modal zeigen und freigeben.</summary>
    class procedure Execute(const ATitle: string; const ALines: TArray<string>); static;
    /// <summary>Schreibgeschütztes Feld mit den Zeilen des Unterschieds; gehört dem Fenster.</summary>
    property Lines: TMemo read FLines;
    /// <summary>Knopf „Schließen“; gehört dem Fenster.</summary>
    property CloseButton: TButton read FClose;
  end;

implementation

uses
  Atlas.Vcl.Forms.Strings;

{ TAtlasUndoDiffView }

const
  cViewWidth = 760;
  cViewHeight = 480;
  /// <summary>Leiste mit dem Knopf unten: Höhe und Rand.</summary>
  cBottomHeight = 40;
  cGap = 8;

{ TAtlasUndoDiffView }

constructor TAtlasUndoDiffView.CreateView(AOwner: TComponent; const ATitle: string; const ALines: TArray<string>);
var
  mBottom: TPanel;
  mLine: string;
begin
  inherited CreateDialog(AOwner, ATitle, cViewWidth);
  BorderIcons := [biSystemMenu, biMaximize];
  Position := poScreenCenter;
  ClientHeight := ScaleValue(cViewHeight);
  KeyPreview := True;
  mBottom := TPanel.Create(Self);
  mBottom.Parent := Self;
  mBottom.Align := alBottom;
  mBottom.BevelOuter := bvNone;
  mBottom.Height := ScaleValue(cBottomHeight);
  FClose := TButton.Create(Self);
  FClose.Parent := mBottom;
  FClose.Caption := TAtlasFormsStrings.Text(TAtlasFormsTextId.Close);
  FClose.ModalResult := mrCancel;
  FClose.Cancel := True;
  FClose.Default := True;
  FClose.Anchors := [akTop, akRight];
  FClose.Top := ScaleValue(cGap);
  FClose.Left := mBottom.Width - FClose.Width - ScaleValue(cGap);
  FLines := TMemo.Create(Self);
  FLines.Parent := Self;
  FLines.Align := alClient;
  FLines.AlignWithMargins := True;
  FLines.ReadOnly := True;
  FLines.WordWrap := False;
  FLines.ScrollBars := ssBoth;
  FLines.Font.Name := 'Consolas';
  FLines.Lines.BeginUpdate;
  try
    for mLine in ALines do
    begin
      FLines.Lines.Add(mLine);
    end;
  finally
    FLines.Lines.EndUpdate;
  end;
end;

class procedure TAtlasUndoDiffView.Execute(const ATitle: string; const ALines: TArray<string>);
var
  mView: TAtlasUndoDiffView;
begin
  mView := TAtlasUndoDiffView.CreateView(nil, ATitle, ALines);
  try
    mView.ShowModal;
  finally
    mView.Free;
  end;
end;

end.
