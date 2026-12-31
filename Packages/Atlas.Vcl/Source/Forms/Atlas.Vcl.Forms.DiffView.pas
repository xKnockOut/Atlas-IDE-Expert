/// <summary>Kleines Fenster mit dem Unterschied einer Atlas-Änderung (#721) als Zeilen vorher und nachher in fester
/// Schrift.</summary>
/// <remarks>
/// Unterschied einer Atlas-Änderung (#721) aus der Liste „Atlas-Änderungen“:
/// ein kleines Fenster mit den Zeilen vorher („- “) und nachher („+ “) in
/// fester Schrift, Esc oder „Schließen“ beendet es. Der Text kommt vom
/// Aufrufer (TAtlasUndoMessages.DiffLines). Die Suche im Verlauf (#2289)
/// öffnet es an der Zeile mit dem Suchtext.</remarks>
unit Atlas.Vcl.Forms.DiffView;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Forms,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.Vcl.Forms.Dialog,
  Atlas.Text.TestSeam;

type
  TAtlasUndoDiffView = class(TAtlasDialog)
  private
    FLines: TMemo;
    FClose: TButton;
    // Zeile, an der sich das Fenster öffnet; -1 = Anfang.
    FStartLine: Integer;
  protected
    /// <summary>Rollt zur Startzeile; erst hier, denn das Thema der IDE erzeugt das Fenster kurz vorher neu.</summary>
    procedure DoShow; override;
  public
    /// <summary>Baut das Fenster mit Titel ATitle und den Zeilen ALines („- “ vorher, „+ “ nachher) in fester Schrift,
    /// mittig auf dem Bildschirm; zeigt es nicht.</summary>
    constructor CreateView(AOwner: TComponent; const ATitle: string; const ALines: TArray<string>);
    /// <summary>Modal zeigen und freigeben.</summary>
    class procedure Execute(const ATitle: string; const ALines: TArray<string>); static;
    /// <summary>Wie Execute, geöffnet an der Zeile ALine (0-basiert) wie ShowLine (#2289).</summary>
    class procedure ExecuteAt(const ATitle: string; const ALines: TArray<string>; ALine: Integer); static;
    /// <summary>Rollt zur Zeile ALine (0-basiert) mit einigen Zeilen davor und markiert sie; ohne die Zeile bleibt
    /// der Anfang stehen.</summary>
    procedure ShowLine(ALine: Integer);
    /// <summary>Schreibgeschütztes Feld mit den Zeilen des Unterschieds (für Tests); gehört dem Fenster.</summary>
    [TestSeam]
    property Lines: TMemo read FLines;
    /// <summary>Knopf „Schließen“ (für Tests); gehört dem Fenster.</summary>
    [TestSeam]
    property CloseButton: TButton read FClose;
  end;

implementation

uses
  System.Math,
  Winapi.Messages,
  Atlas.Vcl.Forms.Strings;

{ TAtlasUndoDiffView }

const
  cViewWidth = 760;
  cViewHeight = 480;
  /// <summary>Leiste mit dem Knopf unten: Höhe und Rand.</summary>
  cBottomHeight = 40;
  cGap = 8;
  /// <summary>Zeilen, die über der gezeigten Zeile sichtbar bleiben.</summary>
  cLinesAbove = 5;

{ TAtlasUndoDiffView }

constructor TAtlasUndoDiffView.CreateView(AOwner: TComponent; const ATitle: string; const ALines: TArray<string>);
var
  mBottom: TPanel;
begin
  inherited CreateDialog(AOwner, ATitle, cViewWidth);
  FStartLine := -1;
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
  // Die Zeile aus ShowLine bleibt sichtbar, solange der Knopf den Fokus hat.
  FLines.HideSelection := False;
  FLines.ScrollBars := ssBoth;
  FLines.Font.Name := 'Consolas';
  // In einem Stück: Einzeln angehängt, brauchen Tausende Zeilen Sekunden.
  FLines.Lines.Text := string.Join(sLineBreak, ALines);
end;

procedure TAtlasUndoDiffView.DoShow;
begin
  inherited DoShow;
  ShowLine(FStartLine);
end;

procedure TAtlasUndoDiffView.ShowLine(ALine: Integer);
begin
  if (ALine < 0) or (ALine >= FLines.Lines.Count) then
  begin
    Exit;
  end;
  FLines.SelStart := FLines.Perform(EM_LINEINDEX, ALine, 0);
  FLines.SelLength := Length(FLines.Lines[ALine]);
  FLines.Perform(EM_LINESCROLL, 0, Max(ALine - cLinesAbove, 0) - FLines.Perform(EM_GETFIRSTVISIBLELINE, 0, 0));
end;

class procedure TAtlasUndoDiffView.Execute(const ATitle: string; const ALines: TArray<string>);
begin
  ExecuteAt(ATitle, ALines, -1);
end;

class procedure TAtlasUndoDiffView.ExecuteAt(const ATitle: string; const ALines: TArray<string>; ALine: Integer);
var
  mView: TAtlasUndoDiffView;
begin
  mView := TAtlasUndoDiffView.CreateView(nil, ATitle, ALines);
  try
    mView.FStartLine := ALine;
    mView.ShowModal;
  finally
    mView.Free;
  end;
end;

end.
