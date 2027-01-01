/// <summary>Gemeinsamer Stand der Tafel, den Scroller, Menüs und Arranger lesen und über den sie sich
/// aufrufen.</summary>
/// <remarks>
/// Gemeinsamer Stand der Tafel (#753, #3096): TAtlasWelcomeBoardBase hält Kopf,
/// Scrollbox, Bereichs-Frames, Layout, Quelle und Verteilung, die Scroller, Menüs
/// und Arranger lesen, und reicht Aufrufe zwischen ihnen weiter (abstrakte
/// Methoden, die TAtlasWelcomeBoardFrame an seine Teile gibt). So kennen die
/// Teile nur diese Unit und nicht einander.</remarks>
unit Atlas.IDE.Welcome.Page.Hosting.Board.Shared;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Types,
  System.Generics.Collections,
  Vcl.Controls,
  Vcl.Forms,
  Atlas.IDE.Welcome.Page.Hosting.Flow,
  Atlas.IDE.Welcome.Page.Hosting.Frame,
  Atlas.IDE.Welcome.Page.Hosting.Header,
  Atlas.IDE.Welcome.Page.Hosting.Arrange,
  Atlas.IDE.Welcome.Page.Contract.Rules,
  Atlas.IDE.Welcome.Page.Contract.Sources,
  Atlas.IDE.Welcome.Page.Contract;

type
  /// <summary>Name abfragen (Neues Layout, Umbenennen); False = abgebrochen.</summary>
  TAtlasWelcomeAskName = reference to function(const APrompt: string; var AName: string): Boolean;
  /// <summary>Rückfrage bzw. Hinweis; True = ja.</summary>
  TAtlasWelcomeConfirm = reference to function(const AText: string; AQuestion: Boolean): Boolean;

  /// <summary>Stand der Quelle „Seite anpassen“ beim letzten Rebuild.</summary>
  TAtlasWelcomeBoardSourceState = record
    CanCustomize: Boolean;
    Editing: Boolean;
    Catalog: TArray<TAtlasWelcomeCatalogEntry>;
    LayoutNames: TArray<string>;
    ActiveLayout: string;
  end;

  /// <summary>Bereiche und ihre Verteilung, wie zuletzt gesetzt.</summary>
  TAtlasWelcomeBoardPlacement = record
    Sections: TArray<TAtlasWelcomeSection>;
    Wanted: Integer;
    Placing: Boolean;
    Columns: TArray<TArray<string>>;
    Cells: TAtlasWelcomeCells;
    Placed: TArray<TAtlasWelcomePlaced>;
  end;

  /// <summary>Tafel aus Sicht ihrer Teile (Scroller, Menüs, Arranger): Stand zum Lesen und die Aufrufe, die ein
  /// Teil an ein anderes richtet.</summary>
  TAtlasWelcomeBoardBase = class(TAtlasWelcomeFrame)
  public const
    cGap = 12;
    /// <summary>Mindestbreite einer Spalte beim Verteilen.</summary>
    cMinColumnWidth = 120;
    /// <summary>Mit AutoFold: schmaler als das faltet eine Spalte unter die vorige.</summary>
    cFoldWidth = 280;
  protected
    FRules: TAtlasWelcomeRuleSet;
    FHeader: TAtlasWelcomeHeaderFrame;
    FScroll: TScrollBox;
    FViews: TObjectDictionary<string, TAtlasWelcomeSectionFrame>;
    FLayout: TAtlasWelcomeLayout;
    FSource: IAtlasWelcomeArrangeSource;
    FState: TAtlasWelcomeBoardSourceState;
    FPlacement: TAtlasWelcomeBoardPlacement;
  public
    /// <summary>Frame des Bereichs AId (Groß/klein egal); nil ohne.</summary>
    function View(const AId: string): TAtlasWelcomeSectionFrame;
    /// <summary>Alle Bereichs-Frames (ohne Reihenfolge).</summary>
    function Views: TArray<TAtlasWelcomeSectionFrame>;
    /// <summary>Bereiche, deren Frame es gibt, in der Reihenfolge des letzten Rebuild.</summary>
    function ViewSections: TArray<TAtlasWelcomeSection>;
    /// <summary>Griff bzw. Werkzeuge eines Bereichs im Bearbeitungsmodus; nil ohne.</summary>
    function GripOf(const AId: string): TAtlasWelcomeGrip;
    /// <summary>Werkzeuge im Titel des Bereichs AId; nil ohne.</summary>
    function ToolsOf(const AId: string): TAtlasWelcomeSectionTools;
    /// <summary>Liegt AControl in der Tafel (Kopf, Leisten, Bereiche)?</summary>
    function Contains(AControl: TControl): Boolean;
    /// <summary>Stelle des Bereichs AId im Katalog der Quelle; -1 ohne.</summary>
    function CatalogIndex(const AId: string): Integer;
    /// <summary>AProc mit der Quelle über die Nachrichtenschleife; ohne Quelle nichts.</summary>
    procedure Later(const AProc: TProc<IAtlasWelcomeArrangeSource>);
    /// <summary>Schaltet den Bearbeitungsmodus über die Nachrichtenschleife ein oder aus.</summary>
    procedure SetEditingLater(AOn: Boolean);
    /// <summary>„Bereich AId zeigen“ an der Einfügelinie; danach wieder die Vorgabe.</summary>
    procedure ShowAtTarget(const AId: string);
    /// <summary>Layout lokal ändern, neu verteilen und über die Quelle speichern.</summary>
    procedure Rearranged(const ALayout: TAtlasWelcomeLayout); virtual; abstract;
    /// <summary>Ziel der Einfügelinie lesen und auf die Vorgabe zurücksetzen.</summary>
    procedure TakeInsertTarget(out AColumn: Integer; out ABefore: string); virtual; abstract;
    /// <summary>Gezogener Bereich; '' = keiner.</summary>
    function DraggedId: string; virtual; abstract;
    /// <summary>Beim Ziehen: Zeiger an AScreen (Einfügelinie nachführen).</summary>
    procedure DragMove(const AScreen: TPoint); virtual; abstract;
    /// <summary>Beim Ziehen am oberen und unteren Rand scrollen bzw. damit aufhören.</summary>
    procedure EdgeScroll(const AScreen: TPoint); virtual; abstract;
    /// <summary>Hält das Scrollen am Rand beim Ziehen an.</summary>
    procedure StopEdgeScroll; virtual; abstract;
    /// <summary>Kontextmenü an Titel und Fläche von AFrame; AOn = False nimmt es ab.</summary>
    procedure AttachSectionMenu(AFrame: TAtlasWelcomeSectionFrame; AOn: Boolean); virtual; abstract;
    /// <summary>Menü „Layout“ (ALayoutMenu) bzw. „Bereich hinzufügen“ füllen und an AWhere zeigen.</summary>
    procedure PopupBarMenu(ALayoutMenu: Boolean; const AWhere: TPoint); virtual; abstract;
    /// <summary>Regeln der Tafel und ihrer Teile; leer, bis die Tafel sie bekommt.</summary>
    property Rules: TAtlasWelcomeRuleSet read FRules;
    /// <summary>Kennungen je Spalte, wie zuletzt verteilt.</summary>
    property Columns: TArray<TArray<string>> read FPlacement.Columns;
    /// <summary>Zellen der aktuellen Verteilung.</summary>
    property Cells: TAtlasWelcomeCells read FPlacement.Cells;
    /// <summary>Lage der Bereiche in der aktuellen Verteilung.</summary>
    property Placed: TArray<TAtlasWelcomePlaced> read FPlacement.Placed;
    /// <summary>Kopf der Tafel.</summary>
    property Header: TAtlasWelcomeHeaderFrame read FHeader;
    /// <summary>Layout, wie zuletzt gesetzt bzw. lokal bearbeitet.</summary>
    property Layout: TAtlasWelcomeLayout read FLayout;
    /// <summary>„Seite anpassen“ (#767); nil = ohne Leiste und Bearbeitungsmodus. Vor Rebuild setzen.</summary>
    property Source: IAtlasWelcomeArrangeSource read FSource write FSource;
    /// <summary>Stand der Quelle beim letzten Rebuild.</summary>
    property State: TAtlasWelcomeBoardSourceState read FState;
    /// <summary>Bearbeitungsmodus an?</summary>
    property Editing: Boolean read FState.Editing;
    /// <summary>Scrollbare Fläche unter Kopf und Leiste.</summary>
    property ScrollBox: TScrollBox read FScroll;
  end;

/// <summary>AValue logische Pixel in der Auflösung von AControl.</summary>
function WelcomeScaled(AControl: TControl; AValue: Integer): Integer;
/// <summary>Kann AControl jetzt den Fokus nehmen? Nur mit sichtbarer Form: CanFocus allein lässt eine verborgene
/// durch („kann den Fokus nicht erhalten“).</summary>
function CanTakeFocus(AControl: TWinControl): Boolean;

implementation

uses
  Winapi.Windows,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Diagnostics.MainThread;

function WelcomeScaled(AControl: TControl; AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, AControl.CurrentPPI, 96);
end;

function CanTakeFocus(AControl: TWinControl): Boolean;
var
  mForm: TCustomForm;
begin
  mForm := GetParentForm(AControl);
  Result := AControl.CanFocus and AControl.Showing and not AControl.Focused and (mForm <> nil) and mForm.Visible;
end;

/// <summary>Element von AParent, das von AClass ist; nil ohne.</summary>
function ChildOf(AParent: TWinControl; AClass: TControlClass): TControl;
var
  mIndex: Integer;
begin
  for mIndex := 0 to AParent.ControlCount - 1 do
  begin
    if AParent.Controls[mIndex] is AClass then
    begin
      Exit(AParent.Controls[mIndex]);
    end;
  end;
  Result := nil;
end;

{ TAtlasWelcomeBoardBase }

function TAtlasWelcomeBoardBase.View(const AId: string): TAtlasWelcomeSectionFrame;
begin
  if (FViews = nil) or not FViews.TryGetValue(LowerCase(AId), Result) then
  begin
    Result := nil;
  end;
end;

function TAtlasWelcomeBoardBase.Views: TArray<TAtlasWelcomeSectionFrame>;
begin
  Result := nil;
  if FViews <> nil then
  begin
    Result := FViews.Values.ToArray;
  end;
end;

function TAtlasWelcomeBoardBase.ViewSections: TArray<TAtlasWelcomeSection>;
var
  mSection: TAtlasWelcomeSection;
begin
  Result := nil;
  for mSection in FPlacement.Sections do
  begin
    if View(mSection.Id) <> nil then
    begin
      Result := Result + [mSection];
    end;
  end;
end;

function TAtlasWelcomeBoardBase.GripOf(const AId: string): TAtlasWelcomeGrip;
var
  mFrame: TAtlasWelcomeSectionFrame;
begin
  Result := nil;
  mFrame := View(AId);
  if mFrame <> nil then
  begin
    Result := TAtlasWelcomeGrip(ChildOf(mFrame.TitleBar, TAtlasWelcomeGrip));
  end;
end;

function TAtlasWelcomeBoardBase.ToolsOf(const AId: string): TAtlasWelcomeSectionTools;
var
  mFrame: TAtlasWelcomeSectionFrame;
begin
  Result := nil;
  mFrame := View(AId);
  if mFrame <> nil then
  begin
    Result := TAtlasWelcomeSectionTools(ChildOf(mFrame.TitleBar, TAtlasWelcomeSectionTools));
  end;
end;

function TAtlasWelcomeBoardBase.Contains(AControl: TControl): Boolean;
var
  mControl: TControl;
begin
  mControl := AControl;
  while mControl <> nil do
  begin
    if mControl = Self then
    begin
      Exit(True);
    end;
    mControl := mControl.Parent;
  end;
  Result := False;
end;

function TAtlasWelcomeBoardBase.CatalogIndex(const AId: string): Integer;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(FState.Catalog) do
  begin
    if SameText(FState.Catalog[mIndex].Id, AId) then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

procedure TAtlasWelcomeBoardBase.Later(const AProc: TProc<IAtlasWelcomeArrangeSource>);
var
  mSource: IAtlasWelcomeArrangeSource;
begin
  mSource := FSource;
  if mSource = nil then
  begin
    Exit;
  end;
  // Über die Nachrichtenschleife: Der Aufruf baut die Tafel neu auf und gäbe sonst das klickende Element frei.
  TAtlasMainThread.ForceQueue(TAtlasFeature.WelcomePage,
    procedure
    begin
      TAtlasGuard.Run(TAtlasFeature.WelcomePage,
        procedure
        begin
          AProc(mSource);
        end);
    end);
end;

procedure TAtlasWelcomeBoardBase.SetEditingLater(AOn: Boolean);
begin
  Later(
    procedure(ASource: IAtlasWelcomeArrangeSource)
    begin
      ASource.SetEditing(AOn);
    end);
end;

procedure TAtlasWelcomeBoardBase.ShowAtTarget(const AId: string);
var
  mId, mBefore: string;
  mColumn: Integer;
begin
  mId := AId;
  TakeInsertTarget(mColumn, mBefore);
  Later(
    procedure(ASource: IAtlasWelcomeArrangeSource)
    begin
      ASource.ShowSection(mId, mColumn, mBefore);
    end);
end;

end.
