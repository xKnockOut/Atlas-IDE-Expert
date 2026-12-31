/// <summary>Untere Teile des Fensters „Atlas-Selbsttest“: Tastenzeile, Statuszeile, Einzelheiten und Teiler.</summary>
/// <remarks>
/// Untere Teile des Fensters „Atlas-Selbsttest“ (#3638): die Tastenzeile (bricht um), die Statuszeile (kürzt mit „…“),
/// die Einzelheiten zum gewählten Szenario und der Teiler darüber. Die Einzelheiten behalten die gezogene Höhe, geben
/// bei kleinem Fenster aber nach, bis der Baum seine Mindesthöhe hat (TAtlasSelfTestLayout). Die Steuerelemente gehören
/// dem Frame.</remarks>
unit Atlas.IDE.SelfTest.Scenarios.Hosting.Bottom;

interface

uses
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.StdCtrls,
  Vcl.ExtCtrls,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Measure,
  Atlas.Vcl.Controls.WrapLabel;

type
  TAtlasSelfTestBottom = class(TComponent)
  private
    FFrame: TWinControl;
    FMeasure: TAtlasSelfTestMeasure;
    FKeys: TAtlasWrapLabel;
    FStatusBar: TPanel;
    FStatus: TLabel;
    FDetails: TMemo;
    FSplitter: TSplitter;
    /// <summary>Höhe der Einzelheiten, die zuletzt gezogen wurde (Pixel bei CurrentPPI).</summary>
    FWanted: Integer;
    FOnMoved: TProc;
    /// <summary>Baut die Tastenzeile als unterste Zeile (bricht um).</summary>
    procedure BuildKeys;
    /// <summary>Baut die Statuszeile über der Tastenzeile (volle Breite, mit „…“ gekürzt).</summary>
    procedure BuildStatus;
    /// <summary>Baut die Einzelheiten (nur lesbar) und den Teiler darüber.</summary>
    procedure BuildDetails;
    /// <summary>Teiler gezogen: neue Höhe der Einzelheiten merken und OnMoved melden.</summary>
    procedure SplitterMoved(Sender: TObject);
  public
    /// <summary>Baut die Teile als unterste von AFrame (Tastenzeile zuletzt, darüber Statuszeile und
    /// Einzelheiten).</summary>
    constructor Create(AFrame: TWinControl; AMeasure: TAtlasSelfTestMeasure); reintroduce;
    /// <summary>Text der Statuszeile setzen (auch als Hinweis, falls er gekürzt wird).</summary>
    procedure SetStatus(const AStatus: string);
    /// <summary>Einzelheiten zeigen (eine Zeile je Eintrag).</summary>
    procedure ShowLines(const ALines: TArray<string>);
    /// <summary>Höhe der Einzelheiten anpassen, wenn der Baum ATreeHeight Pixel hat.</summary>
    procedure Fit(ATreeHeight: Integer);
    /// <summary>Gezogene Höhe nach einem DPI-Wechsel (Faktor AM / AD) umrechnen.</summary>
    procedure ScaleChanged(AM, AD: Integer);
    /// <summary>Tastenzeile mit den Kürzeln des Fensters.</summary>
    property Keys: TAtlasWrapLabel read FKeys;
    /// <summary>Fläche der Statuszeile.</summary>
    property StatusBar: TPanel read FStatusBar;
    /// <summary>Beschriftung der Statuszeile.</summary>
    property Status: TLabel read FStatus;
    /// <summary>Einzelheiten zum gewählten Szenario.</summary>
    property Details: TMemo read FDetails;
    /// <summary>Der Teiler wurde gezogen; die Höhen sind neu zu rechnen (Fit).</summary>
    property OnMoved: TProc read FOnMoved write FOnMoved;
  end;

implementation

uses
  Winapi.Windows,
  System.UITypes,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Layout,
  Atlas.IDE.SelfTest.Scenarios.Hosting.Texts,
  Atlas.Plugin.Calls.Optional,
  Atlas.Vcl.Controls.SplitPane;

type
  TId = TAtlasSelfTestHostingTextId;

const
  /// <summary>Höhe der Statuszeile samt Rand, logische Pixel.</summary>
  cStatusHeight = 24;

{ TAtlasSelfTestBottom }

constructor TAtlasSelfTestBottom.Create(AFrame: TWinControl; AMeasure: TAtlasSelfTestMeasure);
begin
  inherited Create(AFrame);
  FFrame := AFrame;
  FMeasure := AMeasure;
  FWanted := FMeasure.Scaled(TAtlasSelfTestLayout.cDetailsHeight);
  BuildKeys;
  BuildStatus;
  BuildDetails;
end;

procedure TAtlasSelfTestBottom.BuildKeys;
var
  mGap: Integer;
begin
  mGap := FMeasure.Scaled(TAtlasSelfTestLayout.cGap);
  // alBottom von unten nach oben: Tastenzeile, Statuszeile (danach die Einzelheiten und ihr Teiler).
  FKeys := TAtlasWrapLabel.Create(FFrame);
  FKeys.Caption := TAtlasSelfTestHostingTexts.Text(TId.KeyLine);
  FKeys.AlignWithMargins := True;
  FKeys.Margins.SetBounds(mGap, mGap div 2, mGap, mGap div 2);
  FKeys.Align := alBottom;
  FKeys.Parent := FFrame;
end;

procedure TAtlasSelfTestBottom.BuildStatus;
var
  mGap: Integer;
begin
  mGap := FMeasure.Scaled(TAtlasSelfTestLayout.cGap);
  FStatusBar := TPanel.Create(FFrame);
  FStatusBar.Height := FMeasure.Scaled(cStatusHeight);
  FStatusBar.BevelOuter := bvNone;
  FStatusBar.ShowCaption := False;
  FStatusBar.Align := alBottom;
  FStatusBar.Parent := FFrame;
  // Volle Breite und mit „…“ gekürzt: Bei schmalem Fenster lief die Zeile sonst unter den Rand.
  FStatus := TLabel.Create(FFrame);
  FStatus.AutoSize := False;
  FStatus.ShowAccelChar := False;
  FStatus.EllipsisPosition := epEndEllipsis;
  FStatus.ShowHint := True;
  FStatus.AlignWithMargins := True;
  FStatus.Margins.SetBounds(mGap, mGap div 2, mGap, 0);
  FStatus.Align := alClient;
  FStatus.Parent := FStatusBar;
end;

procedure TAtlasSelfTestBottom.BuildDetails;
begin
  FDetails := TMemo.Create(FFrame);
  FDetails.Height := FWanted;
  FDetails.ReadOnly := True;
  FDetails.ScrollBars := TScrollStyle.ssVertical;
  FDetails.HideSelection := False;
  FDetails.Align := alBottom;
  FDetails.Parent := FFrame;
  // Über den Einzelheiten, nicht über der Statuszeile (TAtlasSplitPane stellt ihn vor dem Ausrichten darüber).
  FSplitter := TAtlasSplitPane.Place(FFrame, FFrame, FDetails, alBottom, TAtlasSelfTestLayout.cMinDetailsHeight,
    TAtlasSelfTestLayout.cSplitterHeight);
  FSplitter.AutoSnap := False;
  FSplitter.ResizeStyle := rsUpdate;
  FSplitter.OnMoved := SplitterMoved;
end;

procedure TAtlasSelfTestBottom.SplitterMoved(Sender: TObject);
begin
  FWanted := FDetails.Height;
  TAtlasCalls.Call(FOnMoved);
end;

procedure TAtlasSelfTestBottom.SetStatus(const AStatus: string);
begin
  FStatus.Caption := AStatus;
  FStatus.Hint := AStatus;
end;

procedure TAtlasSelfTestBottom.ShowLines(const ALines: TArray<string>);
begin
  FDetails.Text := string.Join(sLineBreak, ALines);
end;

procedure TAtlasSelfTestBottom.Fit(ATreeHeight: Integer);
var
  mHeight: Integer;
begin
  mHeight := TAtlasSelfTestLayout.DetailsHeight(ATreeHeight + FDetails.Height, FWanted,
    FMeasure.Scaled(TAtlasSelfTestLayout.cMinTreeHeight), FMeasure.Scaled(TAtlasSelfTestLayout.cMinDetailsHeight));
  if mHeight <> FDetails.Height then
  begin
    FDetails.Height := mHeight;
  end;
end;

procedure TAtlasSelfTestBottom.ScaleChanged(AM, AD: Integer);
begin
  FWanted := MulDiv(FWanted, AM, AD);
end;

end.
