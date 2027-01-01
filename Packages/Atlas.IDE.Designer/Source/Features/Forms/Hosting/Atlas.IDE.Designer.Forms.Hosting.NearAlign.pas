/// <summary>Untermenü „Fast bündige Kanten“ (#746) im Menü „Anordnen“ in der IDE.</summary>
/// <remarks>Die Rechnung macht TAtlasNearAlign je Parent mit seinen Kindern:
/// - Übergangen werden Steuerelemente mit Align und Klassen aus
///   designer.nearAlignment.ignoreClasses (samt Nachfahren).
/// - Die Grundlinie ist aus der Schrift genähert: Beschriftung oben plus
///   Oberlänge, Eingabefelder, Listen und Knöpfe mittig.
/// - „Anzeigen“ rahmt die betroffenen Steuerelemente einige Sekunden mit
///   Kante und Versatz ein (TAtlasDesignerOutlines) und schreibt die Funde in
///   die Meldungsansicht.
/// - „Alle angleichen“ setzt alle Funde um; „Angleichen rückgängig“ setzt den
///   Stand davor zurück, soweit seitdem nichts geändert wurde
///   (TAtlasDesignerSnapshot).
/// - Ausnahmen liegen je Ordner in .atlas-nearalign.json neben den Formularen
///   (TAtlasNearExceptions), damit sie mit dem Projekt eingecheckt werden.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Forms.Hosting.NearAlign;

interface

uses
  Winapi.Windows, // vor Vcl.Graphics, sonst verdeckt es TBitmap
  System.SysUtils,
  System.Classes,
  Vcl.Controls,
  Vcl.Graphics,
  Vcl.ExtCtrls,
  Atlas.IDE.Designer.Forms.Hosting.Context,
  Atlas.IDE.Designer.Forms.Hosting.Outlines,
  Atlas.IDE.Designer.Forms.Hosting.Snapshot,
  Atlas.IDE.Designer.Forms.Hosting.Tool;

type
{$SCOPEDENUMS ON}
  TAtlasNearCommand = (Show, FixAll, MarkSelection, RemoveSelection, Undo);
{$SCOPEDENUMS OFF}

  TAtlasIdeNearAlign = class(TAtlasIdeDesignerTool)
  public const
    cFileName = '.atlas-nearalign.json';
    cShowMilliseconds = 8000;
  private
    FSnapshot: TAtlasDesignerSnapshot;
    FTimer: TTimer;
    /// <summary>Takt: blendet die Markierungen aus.</summary>
    procedure TimerTick(Sender: TObject);
    /// <summary>Zeigt die Umrisse AOutlines über ARoot für eine Weile.</summary>
    procedure ShowOutlines(ARoot: TWinControl; const AOutlines: TArray<TAtlasOutline>);
    /// <summary>Markiert die fast bündigen Kanten.</summary>
    procedure DoShow;
    /// <summary>Gleicht alle fast bündigen Kanten an.</summary>
    procedure DoFixAll;
    /// <summary>Nimmt die markierten Kanten als Ausnahme auf (AAdd) oder wieder heraus.</summary>
    procedure DoMark(AAdd: Boolean);
  public
    /// <summary>Stoppt auch den Takt der verzögerten Anzeige.</summary>
    procedure HideOutlines; override;
    /// <summary>AOnMessage: Zeile in der Meldungsansicht.</summary>
    constructor Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>);
    destructor Destroy; override;
    /// <summary>Führt den Befehl ACommand aus.</summary>
    procedure Execute(ACommand: TAtlasNearCommand);
    /// <summary>Lässt sich der letzte Schritt rückgängig machen?</summary>
    function CanUndo: Boolean;
    /// <summary>Grundlinie von AControl im Parent aus der Schrift genähert; -1 ohne einzeiligen Text.</summary>
    class function Baseline(AControl: TControl; ACanvas: TCanvas): Integer; static;
  end;

implementation

uses
  System.Types,
  System.IOUtils,
  Vcl.StdCtrls,
  ToolsAPI,
  Atlas.IDE.Designer.Forms.Contract.NearAlign,
  Atlas.IDE.Designer.Forms.Hosting.Settings,
  Atlas.IDE.Designer.Forms.Hosting.Texts,
  Atlas.IDE.Designer.Forms.Hosting.ExceptionFile,
  Atlas.IDE.Designer.Forms.Hosting.Access,
  Atlas.Text.Numbers;

const
  cListLimit = 10;

type
  /// <summary>Zugang zu Font (geschützt in TControl).</summary>
  TControlAccess = class(TControl);

  /// <summary>Ein Parent: seine Kinder, deren Daten für die Rechnung und die Funde.</summary>
  TNearGroup = record
    Controls: TArray<TControl>;
    Items: TArray<TAtlasAlignItem>;
    Findings: TArray<TAtlasNearFinding>;
  end;

  /// <summary>Formular und Einstellungen eines Laufs.</summary>
  TNearScan = record
    Root: TWinControl;
    FormFile: string;
    Groups: TArray<TNearGroup>;
  end;

function Ignored(AControl: TControl; const AClasses: TArray<string>): Boolean;
var
  mClass: TClass;
  mName: string;
begin
  Result := AControl.Align <> alNone;
  mClass := AControl.ClassType;
  while not Result and (mClass <> nil) do
  begin
    for mName in AClasses do
    begin
      Result := Result or SameText(Trim(mName), mClass.ClassName);
    end;
    mClass := mClass.ClassParent;
  end;
end;

/// <summary>Hat AControl eine einzeilige Textzeile (Beschriftung, Eingabefeld, Liste, Knopf)?</summary>
function HasTextLine(AControl: TControl): Boolean;
begin
  Result := (AControl is TCustomLabel) or (AControl is TCustomEdit) or (AControl is TCustomComboBox) or
    (AControl is TButtonControl) or (AControl is TCustomStaticText);
  Result := Result and not (AControl is TCustomMemo);
end;

/// <summary>Grundlinie aus der Schrift genähert; -1 ohne einzeiligen Text.</summary>
function BaselineOf(AControl: TControl; ACanvas: TCanvas): Integer;
var
  mMetric: TTextMetric;
begin
  Result := -1;
  if not HasTextLine(AControl) then
  begin
    Exit;
  end;
  ACanvas.Font := TControlAccess(AControl).Font;
  if not GetTextMetrics(ACanvas.Handle, mMetric) then
  begin
    Exit;
  end;
  if AControl is TCustomLabel then
  begin
    Result := AControl.Top + mMetric.tmAscent;
  end
  else
  begin
    Result := AControl.Top + (AControl.Height - mMetric.tmHeight) div 2 + mMetric.tmAscent;
  end;
end;

function GroupOf(AParent: TWinControl; ARoot: TComponent; const AClasses: TArray<string>;
  ACanvas: TCanvas): TNearGroup;
var
  mIndex: Integer;
  mControl: TControl;
begin
  Result.Controls := nil;
  Result.Items := nil;
  Result.Findings := nil;
  for mIndex := 0 to AParent.ControlCount - 1 do
  begin
    mControl := AParent.Controls[mIndex];
    if mControl.Owner <> ARoot then
    begin
      Continue;
    end;
    Result.Controls := Result.Controls + [mControl];
    Result.Items := Result.Items + [TAtlasAlignItem.Create(mControl.Name, mControl.BoundsRect,
      BaselineOf(mControl, ACanvas), Ignored(mControl, AClasses))];
  end;
end;

function ExceptionsPath(const AFileName: string): string;
begin
  Result := TPath.Combine(ExtractFilePath(AFileName), TAtlasIdeNearAlign.cFileName);
end;

/// <summary>Ausnahmen aus der Datei neben AFileName; leer ohne lesbare Datei.</summary>
function LoadExceptions(AContext: TAtlasDesignerContext; const AFileName: string): TAtlasExceptionFile;
begin
  Result := TAtlasExceptionFile.Open(ExceptionsPath(AFileName),
    TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerNearKind), AContext.Tool.NearExceptionStores.New);
end;

/// <summary>Alle Parents des aktiven Formulars mit ihren Funden; False ohne Formular mit Fenster.</summary>
function Scan(AContext: TAtlasDesignerContext; out AScan: TNearScan): Boolean;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mSettings: TAtlasDesignerValues;
  mExceptions: IAtlasNearExceptions;
  mBitmap: Vcl.Graphics.TBitmap;
  mParents: TArray<TWinControl>;
  mParent: TWinControl;
  mGroup: TNearGroup;
  mIndex: Integer;
begin
  mSettings := TAtlasDesignerSettings.Current;
  Result := mSettings.DesignerNearAlignment and TAtlasDesignerAccess.Current(mEditor, mRoot) and
    (mRoot is TWinControl);
  if not Result then
  begin
    Exit;
  end;
  AScan.Root := TWinControl(mRoot);
  AScan.FormFile := mEditor.FileName;
  AScan.Groups := nil;
  mParents := [AScan.Root];
  for mIndex := 0 to mRoot.ComponentCount - 1 do
  begin
    if mRoot.Components[mIndex] is TWinControl then
    begin
      mParents := mParents + [TWinControl(mRoot.Components[mIndex])];
    end;
  end;
  mExceptions := LoadExceptions(AContext, AScan.FormFile).Items;
  mBitmap := Vcl.Graphics.TBitmap.Create;
  try
    for mParent in mParents do
    begin
      mGroup := GroupOf(mParent, mRoot, mSettings.DesignerNearAlignmentIgnoreClasses.Split([',', ';']),
        mBitmap.Canvas);
      mGroup.Findings := AContext.Tool.NearAlign.Find(mGroup.Items, mSettings.DesignerNearAlignmentTolerance,
        mSettings.DesignerNearAlignmentBaseline, mExceptions.Keys(ExtractFileName(AScan.FormFile)));
      if Length(mGroup.Findings) > 0 then
      begin
        AScan.Groups := AScan.Groups + [mGroup];
      end;
    end;
  finally
    mBitmap.Free;
    mExceptions := nil;
  end;
end;

function FindingCount(const AScan: TNearScan): Integer;
var
  mGroup: TNearGroup;
begin
  Result := 0;
  for mGroup in AScan.Groups do
  begin
    Inc(Result, Length(mGroup.Findings));
  end;
end;

function FindingText(AContext: TAtlasDesignerContext; const AGroup: TNearGroup;
  const AFinding: TAtlasNearFinding): string;
begin
  Result := AContext.Tool.NearAlign.KeyOf(AGroup.Items[AFinding.Item].Name, AFinding.Edge) + ' ' +
    TTextNumbers.Signed(AFinding.Offset);
end;

/// <summary>Ein Rahmen je betroffenem Steuerelement, beschriftet mit Kanten und Versatz.</summary>
function OutlinesOf(AContext: TAtlasDesignerContext; const AScan: TNearScan): TArray<TAtlasOutline>;
var
  mGroup: TNearGroup;
  mIndex: Integer;
  mFinding: TAtlasNearFinding;
  mParts: TArray<string>;
begin
  Result := nil;
  for mGroup in AScan.Groups do
  begin
    for mIndex := 0 to High(mGroup.Controls) do
    begin
      mParts := nil;
      for mFinding in mGroup.Findings do
      begin
        if mFinding.Item = mIndex then
        begin
          mParts := mParts + [AContext.Tool.NearAlign.EdgeName(mFinding.Edge) + ' '
            + TTextNumbers.Signed(mFinding.Offset)];
        end;
      end;
      if Length(mParts) > 0 then
      begin
        Result := Result + [TAtlasOutline.Create(TAtlasDesignerAccess.BoundsInRoot(mGroup.Controls[mIndex],
          AScan.Root), mGroup.Controls[mIndex].Name + ': ' + string.Join(' ', mParts), True)];
      end;
    end;
  end;
end;

function Selected(const AScan: TNearScan): TArray<string>;
var
  mEditor: IOTAFormEditor;
  mRoot, mComponent: TComponent;
begin
  Result := nil;
  if TAtlasDesignerAccess.Current(mEditor, mRoot) and (mRoot = AScan.Root) then
  begin
    for mComponent in TAtlasDesignerAccess.Selection(mEditor, mRoot) do
    begin
      Result := Result + [mComponent.Name];
    end;
  end;
end;

{ TAtlasIdeNearAlign }

constructor TAtlasIdeNearAlign.Create(AContext: TAtlasDesignerContext; const AOnMessage: TProc<string>);
begin
  inherited Create(AContext, AOnMessage);
  FSnapshot := TAtlasDesignerSnapshot.Create(nil);
  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.Interval := cShowMilliseconds;
  FTimer.OnTimer := TimerTick;
end;

destructor TAtlasIdeNearAlign.Destroy;
begin
  FTimer.Free;
  FSnapshot.Free;
  inherited Destroy;
end;

procedure TAtlasIdeNearAlign.TimerTick(Sender: TObject);
begin
  HideOutlines;
end;

procedure TAtlasIdeNearAlign.ShowOutlines(ARoot: TWinControl; const AOutlines: TArray<TAtlasOutline>);
begin
  ShowOutlinesIn(ARoot, AOutlines);
  FTimer.Enabled := False;
  FTimer.Enabled := True;
end;

procedure TAtlasIdeNearAlign.HideOutlines;
begin
  FTimer.Enabled := False;
  inherited HideOutlines;
end;

procedure TAtlasIdeNearAlign.DoShow;
var
  mScan: TNearScan;
  mGroup: TNearGroup;
  mFinding: TAtlasNearFinding;
  mList: TArray<string>;
begin
  if not Scan(Context, mScan) then
  begin
    Exit;
  end;
  if FindingCount(mScan) = 0 then
  begin
    HideOutlines;
    Say(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerNearNone));
    Exit;
  end;
  mList := nil;
  for mGroup in mScan.Groups do
  begin
    for mFinding in mGroup.Findings do
    begin
      if Length(mList) < cListLimit then
      begin
        mList := mList + [FindingText(Context, mGroup, mFinding)];
      end;
    end;
  end;
  Say(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerNearFound, [FindingCount(mScan),
    string.Join(', ', mList)]));
  ShowOutlines(mScan.Root, OutlinesOf(Context, mScan));
end;

procedure TAtlasIdeNearAlign.DoFixAll;
var
  mEditor: IOTAFormEditor;
  mRoot: TComponent;
  mScan: TNearScan;
  mGroup: TNearGroup;
  mRects: TArray<TRect>;
  mIndex: Integer;
begin
  HideOutlines;
  if not Scan(Context, mScan) or not TAtlasDesignerAccess.Current(mEditor, mRoot) or
    (TAtlasDesignerAccess.DesignerOf(mEditor) = nil) then
  begin
    Exit;
  end;
  if FindingCount(mScan) = 0 then
  begin
    Say(TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerNearNone));
    Exit;
  end;
  FSnapshot.Take(mRoot);
  try
    for mGroup in mScan.Groups do
    begin
      mRects := Context.Tool.NearAlign.FixAll(mGroup.Items, mGroup.Findings);
      for mIndex := 0 to High(mGroup.Controls) do
      begin
        if mGroup.Controls[mIndex].BoundsRect <> mRects[mIndex] then
        begin
          mGroup.Controls[mIndex].BoundsRect := mRects[mIndex];
        end;
      end;
    end;
  finally
    FSnapshot.Keep;
  end;
  TAtlasDesignerAccess.DesignerOf(mEditor).Modified;
  Say(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerNearFixed, [FindingCount(mScan)]));
end;

/// <summary>Schlüssel aller Funde der Steuerelemente ANames.</summary>
function KeysOf(AContext: TAtlasDesignerContext; const AScan: TNearScan; const ANames: TArray<string>): TArray<string>;
var
  mGroup: TNearGroup;
  mFinding: TAtlasNearFinding;
  mName: string;
begin
  Result := nil;
  for mGroup in AScan.Groups do
  begin
    for mFinding in mGroup.Findings do
    begin
      for mName in ANames do
      begin
        if SameText(mName, mGroup.Items[mFinding.Item].Name) then
        begin
          Result := Result + [AContext.Tool.NearAlign.KeyOf(mName, mFinding.Edge)];
        end;
      end;
    end;
  end;
end;

procedure TAtlasIdeNearAlign.DoMark(AAdd: Boolean);
var
  mScan: TNearScan;
  mFile: TAtlasExceptionFile;
  mText: TAtlasDesignerTextId;
  mForm, mReason: string;
  mCount: Integer;
begin
  HideOutlines;
  if not Scan(Context, mScan) then
  begin
    Exit;
  end;
  mForm := ExtractFileName(mScan.FormFile);
  mFile := LoadExceptions(Context, mScan.FormFile);
  if AAdd then
  begin
    mText := TAtlasDesignerTextId.DesignerNearExcepted;
    mCount := Length(KeysOf(Context, mScan, Selected(mScan)));
    mFile.Items.Add(mForm, KeysOf(Context, mScan, Selected(mScan)));
  end
  else
  begin
    mText := TAtlasDesignerTextId.DesignerNearRemoved;
    mCount := mFile.Items.RemoveNames(mForm, Selected(mScan));
  end;
  if mFile.Save(mReason) then
  begin
    Say(TAtlasDesignerStrings.Fmt(mText, [mCount]));
  end
  else
  begin
    Say(TAtlasDesignerStrings.Fmt(TAtlasDesignerTextId.DesignerNearSaveFailed, [mReason]));
  end;
end;

procedure TAtlasIdeNearAlign.Execute(ACommand: TAtlasNearCommand);
begin
  case ACommand of
    TAtlasNearCommand.Show:
      DoShow;
    TAtlasNearCommand.FixAll:
      DoFixAll;
    TAtlasNearCommand.MarkSelection:
      DoMark(True);
    TAtlasNearCommand.RemoveSelection:
      DoMark(False);
    TAtlasNearCommand.Undo:
      begin
        HideOutlines;
        UndoBounds(FSnapshot, TAtlasDesignerStrings.Text(TAtlasDesignerTextId.DesignerNearUndone));
      end;
  end;
end;

function TAtlasIdeNearAlign.CanUndo: Boolean;
begin
  Result := FSnapshot.CanRestore(Context.Surfaces.Active);
end;

class function TAtlasIdeNearAlign.Baseline(AControl: TControl; ACanvas: TCanvas): Integer;
begin
  Result := BaselineOf(AControl, ACanvas);
end;

end.
