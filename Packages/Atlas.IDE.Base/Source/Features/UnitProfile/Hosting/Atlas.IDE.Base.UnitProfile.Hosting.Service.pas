/// <summary>Reiter „Atlas“ unter dem Editor, Gastgeber: Unteransicht anmelden und Abschnitte der Module
/// laden.</summary>
/// <remarks>
/// Reiter „Atlas“ unter dem Editor (#2654), Gastgeber:
/// - Unteransicht: meldet beim Start mit editor.unitTab eine INTACustomEditorSubView bei IOTAEditorViewServices an
///   (Reiter neben Code, Design und Verlauf) und beim Abbau wieder ab. Handles nimmt nur Pascal-Dateien
///   (TAtlasUnitProfileLayout.ProfileFile, auch die .dpr/.dpk, für die die IDE die .dproj nennt) und nur mit
///   editor.unitTab; die IDE legt je Editorfenster einen TAtlasUnitProfileFrame an.
/// - Abschnitte: alle IAtlasUnitProfileSection aus der Registry, geordnet und gefiltert nach editor.unitTab.sections.
///   Display (Reiter gezeigt) lädt sie in den Frame; Hide und ViewClosed leeren ihn, späte Antworten fallen weg.
/// - Ändert sich die Registry (Abschnitt dazu oder weg, Modul entladen), vergisst jeder Frame sofort seine
///   Abschnitte (Modulregel 3) und lädt mit der neuen Liste; danach ruft nichts mehr ein zurückgezogenes Modul.
/// - Doppelklick springt über TAtlasIdeNavigation.GoToLocation; der Knopf eines Blocks ruft Act des Abschnitts.
/// - Fehler zählt die Sicherung TAtlasFeature.UnitProfile; löst sie aus, zeigt der Reiter nichts mehr.
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.Base.UnitProfile.Hosting.Service;

interface

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  Atlas.Plugin.Registration.Contract,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.IDE.Base.Foundation.UnitProfile,
  Atlas.IDE.Base.UnitProfile.Hosting.Frame;

type
  /// <summary>Auf Änderungen der Abschnitte in der Registry hören, bis Revoke der Anmeldung.</summary>
  TAtlasUnitProfileSubscribe = reference to function(const AOnChange: TProc): IAtlasRegistration;

  /// <summary>Was der Reiter von außen braucht.</summary>
  TAtlasUnitProfileHooks = record
    /// <summary>Bereitgestellte IAtlasUnitProfileSection laufender Module.</summary>
    Sections: TFunc<TArray<IInterface>>;
    Subscribe: TAtlasUnitProfileSubscribe;
  end;

  /// <summary>Gastgeber des Reiters „Atlas“; läuft vom Anlegen bis zur Freigabe.</summary>
  TAtlasIdeUnitProfile = class(TComponent)
  public const
    cViewIdentifier = 'Atlas.UnitProfile';
  private
    FHooks: TAtlasUnitProfileHooks;
    /// <summary>Marke für Unteransicht und Änderungsmeldung; gilt bis zur Freigabe.</summary>
    FAlive: IAtlasRequestAlive;
    FFrames: TList<TAtlasUnitProfileFrame>;
    FView: IInterface;
    FViewHandle: Pointer;
    FWatch: IAtlasRegistration;
    /// <summary>Hört auf Änderungen der Abschnitte; nach der Freigabe ohne Wirkung.</summary>
    procedure WatchSections;
    /// <summary>Meldet die Unteransicht bei der IDE an, wenn der Reiter eingeschaltet ist.</summary>
    procedure RegisterView;
    /// <summary>Meldet die Unteransicht ab.</summary>
    procedure UnregisterView;
    /// <summary>Abschnitte geändert: jeden Frame leeren und neu laden.</summary>
    procedure SectionsChanged;
    /// <summary>„Aktualisieren“ im Frame ASender: lädt seine Datei neu.</summary>
    procedure FrameRefresh(ASender: TObject);
  protected
    procedure Notification(AComponent: TComponent; AOperation: TOperation); override;
  public
    /// <summary>Gastgeber mit den Haken AHooks: hört auf die Registry und meldet die Unteransicht an.</summary>
    constructor Create(const AHooks: TAtlasUnitProfileHooks); reintroduce;
    /// <summary>Meldet alles ab und leert die Frames; danach erreicht nichts mehr den Gastgeber.</summary>
    destructor Destroy; override;
    /// <summary>Gezeigte Abschnitte in ihrer Reihenfolge; leer ohne Module oder mit abgewählten.</summary>
    function Sections: TArray<IAtlasUnitProfileSection>;
    /// <summary>Frame der IDE übernehmen (Sprung, Knopf, Aktualisieren) und bis zu seiner Freigabe merken.</summary>
    procedure Adopt(AFrame: TAtlasUnitProfileFrame);
    /// <summary>AFrame zeigt die Unit AFileName.</summary>
    procedure Display(AFrame: TAtlasUnitProfileFrame; const AFileName: string);
  end;

implementation

uses
  ToolsAPI,
  DesignIntf,
  Vcl.Forms,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.Plugin.Settings.Access,
  Atlas.Plugin.UnitProfile.Layout,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.IDE.Base.UnitProfile.Hosting.Texts;

type
  /// <summary>Was die IDE aufruft; reicht an den Gastgeber weiter, solange er lebt.</summary>
  TSubView = class(TInterfacedObject, INTACustomEditorSubView)
  private
    FOwner: TAtlasIdeUnitProfile;
    /// <summary>Marke des Gastgebers; vor jedem Zugriff auf FOwner geprüft.</summary>
    FAlive: IAtlasRequestAlive;
    /// <summary>Gastgeber lebt, Reiter eingeschaltet, Sicherung nicht ausgelöst.</summary>
    function Usable: Boolean;
  public
    /// <summary>Unteransicht des Gastgebers AOwner mit seiner Marke AAlive.</summary>
    constructor Create(AOwner: TAtlasIdeUnitProfile; const AAlive: IAtlasRequestAlive);
    function GetCanCloneView: Boolean;
    function GetCaption: string;
    function GetPriority: Integer;
    function GetViewIdentifier: string;
    procedure Display(const AContext: IInterface; AViewObject: TObject);
    function EditAction(const AContext: IInterface; Action: TEditAction; AViewObject: TObject): Boolean;
    function GetEditState(const AContext: IInterface; AViewObject: TObject): TEditState;
    function Handles(const AContext: IInterface): Boolean;
    procedure Hide(const AContext: IInterface; AViewObject: TObject);
    procedure ViewClosed(const AContext: IInterface; AViewObject: TObject);
    function GetFrameClass: TCustomFrameClass;
    procedure FrameCreated(AFrame: TCustomFrame);
  end;

/// <summary>Sprung an die Stelle; Fehler zählt die Sicherung.</summary>
procedure JumpTo(const AFileName: string; ALine, ACharacter: Integer);
begin
  try
    TAtlasIdeNavigation.GoToLocation(AFileName, ALine, ACharacter);
  except
    on E: Exception do
    begin
      TAtlasGuard.Report(TAtlasFeature.UnitProfile, E);
    end;
  end;
end;

/// <summary>Knopf eines Blocks; Fehler zählt die Sicherung.</summary>
procedure ActOn(ASection: IAtlasUnitProfileSection; AFileName: string);
begin
  try
    ASection.Act(AFileName);
  except
    on E: Exception do
    begin
      TAtlasGuard.Report(TAtlasFeature.UnitProfile, E);
    end;
  end;
end;

/// <summary>Dateien des Moduls hinter AContext; leer ohne.</summary>
function ModuleFilesOf(const AServices: IOTAEditorViewServices; const AContext: IInterface): TArray<string>;
var
  mModule: IOTAModule;
  mIndex: Integer;
begin
  Result := nil;
  if not AServices.ContextToModule(AContext, mModule) or (mModule = nil) then
  begin
    Exit;
  end;
  SetLength(Result, mModule.ModuleFileCount);
  for mIndex := 0 to High(Result) do
  begin
    Result[mIndex] := mModule.ModuleFileEditors[mIndex].FileName;
  end;
end;

/// <summary>Pascal-Datei der Unteransicht; '' ohne. Für die .dpr bzw. .dpk nennt ContextToFilename die .dproj
/// des Projekts, dann gilt die Pascal-Datei unter den Dateien des Moduls.</summary>
function FileOf(const AContext: IInterface): string;
var
  mServices: IOTAEditorViewServices;
  mFileName: string;
begin
  Result := '';
  if (AContext = nil) or not Supports(BorlandIDEServices, IOTAEditorViewServices, mServices) then
  begin
    Exit;
  end;
  if not mServices.ContextToFilename(AContext, mFileName) then
  begin
    mFileName := '';
  end;
  if TAtlasUnitProfileLayout.IsPascalFile(mFileName) then
  begin
    Exit(mFileName);
  end;
  Result := TAtlasUnitProfileLayout.ProfileFile(mFileName, ModuleFilesOf(mServices, AContext));
end;

procedure ClearFrame(AViewObject: TObject);
begin
  if AViewObject is TAtlasUnitProfileFrame then
  begin
    TAtlasUnitProfileFrame(AViewObject).Clear;
  end;
end;

{ TSubView }

constructor TSubView.Create(AOwner: TAtlasIdeUnitProfile; const AAlive: IAtlasRequestAlive);
begin
  inherited Create;
  FOwner := AOwner;
  FAlive := AAlive;
end;

function TSubView.Usable: Boolean;
begin
  Result := FAlive.Alive and TAtlasSettings.Current.UnitTab and not TAtlasGuard.Disabled(TAtlasFeature.UnitProfile);
end;

function TSubView.GetCanCloneView: Boolean;
begin
  Result := True;
end;

function TSubView.GetCaption: string;
begin
  Result := TAtlasUnitProfileStrings.Text(TAtlasUnitProfileTextId.Caption);
end;

function TSubView.GetPriority: Integer;
begin
  // Hinter Code, Design und Verlauf.
  Result := svpLow;
end;

function TSubView.GetViewIdentifier: string;
begin
  Result := TAtlasIdeUnitProfile.cViewIdentifier;
end;

procedure TSubView.Display(const AContext: IInterface; AViewObject: TObject);
begin
  try
    if (AContext = nil) or not Usable or not (AViewObject is TAtlasUnitProfileFrame) then
    begin
      // AContext = nil: Die IDE blendet die Ansicht aus.
      ClearFrame(AViewObject);
      Exit;
    end;
    FOwner.Display(TAtlasUnitProfileFrame(AViewObject), FileOf(AContext));
  except
    on E: Exception do
    begin
      TAtlasGuard.Report(TAtlasFeature.UnitProfile, E);
    end;
  end;
end;

function TSubView.EditAction(const AContext: IInterface; Action: TEditAction; AViewObject: TObject): Boolean;
begin
  Result := False;
end;

function TSubView.GetEditState(const AContext: IInterface; AViewObject: TObject): TEditState;
begin
  Result := [];
end;

function TSubView.Handles(const AContext: IInterface): Boolean;
begin
  Result := False;
  try
    Result := Usable and (FileOf(AContext) <> '');
  except
    on E: Exception do
    begin
      TAtlasGuard.Report(TAtlasFeature.UnitProfile, E);
    end;
  end;
end;

procedure TSubView.Hide(const AContext: IInterface; AViewObject: TObject);
begin
  ClearFrame(AViewObject);
end;

procedure TSubView.ViewClosed(const AContext: IInterface; AViewObject: TObject);
begin
  ClearFrame(AViewObject);
end;

function TSubView.GetFrameClass: TCustomFrameClass;
begin
  Result := TAtlasUnitProfileFrame;
end;

procedure TSubView.FrameCreated(AFrame: TCustomFrame);
begin
  if FAlive.Alive and (AFrame is TAtlasUnitProfileFrame) then
  begin
    FOwner.Adopt(TAtlasUnitProfileFrame(AFrame));
  end;
end;

{ TAtlasIdeUnitProfile }

constructor TAtlasIdeUnitProfile.Create(const AHooks: TAtlasUnitProfileHooks);
begin
  inherited Create(nil);
  FHooks := AHooks;
  FAlive := TAtlasRequestAlive.Create;
  FFrames := TList<TAtlasUnitProfileFrame>.Create;
  WatchSections;
  RegisterView;
end;

destructor TAtlasIdeUnitProfile.Destroy;
var
  mFrame: TAtlasUnitProfileFrame;
begin
  FAlive.Kill;
  if FWatch <> nil then
  begin
    FWatch.Revoke;
    FWatch := nil;
  end;
  UnregisterView;
  for mFrame in FFrames do
  begin
    mFrame.Clear;
    mFrame.OnJump := nil;
    mFrame.OnAct := nil;
    mFrame.OnRefresh := nil;
    mFrame.RemoveFreeNotification(Self);
  end;
  FFrames.Free;
  inherited Destroy;
end;

procedure TAtlasIdeUnitProfile.WatchSections;
var
  mOwner: TAtlasIdeUnitProfile;
  mAlive: IAtlasRequestAlive;
begin
  if not Assigned(FHooks.Subscribe) then
  begin
    Exit;
  end;
  mOwner := Self;
  mAlive := FAlive;
  FWatch := FHooks.Subscribe(
    procedure
    begin
      if not mAlive.Alive then
      begin
        Exit;
      end;
      try
        mOwner.SectionsChanged;
      except
        on E: Exception do
        begin
          TAtlasGuard.Report(TAtlasFeature.UnitProfile, E);
        end;
      end;
    end);
end;

procedure TAtlasIdeUnitProfile.RegisterView;
var
  mServices: IOTAEditorViewServices;
  mView: INTACustomEditorSubView;
begin
  if (FViewHandle <> nil) or not TAtlasSettings.Current.UnitTab or
    not Supports(BorlandIDEServices, IOTAEditorViewServices, mServices) then
  begin
    Exit;
  end;
  // Erst in eine Variable: Ein Objekt direkt am const-Parameter würde nie freigegeben.
  mView := TSubView.Create(Self, FAlive);
  FView := mView;
  FViewHandle := mServices.RegisterEditorSubView(mView);
end;

procedure TAtlasIdeUnitProfile.UnregisterView;
var
  mServices: IOTAEditorViewServices;
begin
  if (FViewHandle <> nil) and Supports(BorlandIDEServices, IOTAEditorViewServices, mServices) then
  begin
    mServices.UnregisterEditorSubView(FViewHandle);
  end;
  FViewHandle := nil;
  FView := nil;
end;

function TAtlasIdeUnitProfile.Sections: TArray<IAtlasUnitProfileSection>;
var
  mItems: TArray<IInterface>;
  mSections: TArray<IAtlasUnitProfileSection>;
  mInfos: TArray<TAtlasUnitProfileSectionInfo>;
  mOrder: TArray<Integer>;
  mItem: IInterface;
  mSection: IAtlasUnitProfileSection;
  mIndex, mCount: Integer;
begin
  Result := nil;
  if not Assigned(FHooks.Sections) then
  begin
    Exit;
  end;
  mItems := FHooks.Sections();
  mSections := nil;
  mInfos := nil;
  SetLength(mSections, Length(mItems));
  SetLength(mInfos, Length(mItems));
  mCount := 0;
  for mItem in mItems do
  begin
    if Supports(mItem, IAtlasUnitProfileSection, mSection) then
    begin
      mSections[mCount] := mSection;
      mInfos[mCount] := mSection.Info;
      Inc(mCount);
    end;
  end;
  SetLength(mSections, mCount);
  SetLength(mInfos, mCount);
  mOrder := TAtlasUnitProfileLayout.Arrange(mInfos, TAtlasSettings.Current.UnitTabSections);
  SetLength(Result, Length(mOrder));
  for mIndex := 0 to High(mOrder) do
  begin
    Result[mIndex] := mSections[mOrder[mIndex]];
  end;
end;

procedure TAtlasIdeUnitProfile.Adopt(AFrame: TAtlasUnitProfileFrame);
begin
  if FFrames.Contains(AFrame) then
  begin
    Exit;
  end;
  FFrames.Add(AFrame);
  AFrame.FreeNotification(Self);
  AFrame.OnRefresh := FrameRefresh;
  AFrame.OnJump := JumpTo;
  AFrame.OnAct := ActOn;
end;

procedure TAtlasIdeUnitProfile.Display(AFrame: TAtlasUnitProfileFrame; const AFileName: string);
begin
  Adopt(AFrame);
  AFrame.ShowFile(AFileName, Sections);
end;

procedure TAtlasIdeUnitProfile.FrameRefresh(ASender: TObject);
var
  mFrame: TAtlasUnitProfileFrame;
begin
  if ASender is TAtlasUnitProfileFrame then
  begin
    mFrame := TAtlasUnitProfileFrame(ASender);
    if mFrame.FileName <> '' then
    begin
      mFrame.ShowFile(mFrame.FileName, Sections);
    end;
  end;
end;

procedure TAtlasIdeUnitProfile.SectionsChanged;
var
  mFrame: TAtlasUnitProfileFrame;
  mFileName: string;
begin
  for mFrame in FFrames.ToArray do
  begin
    // Zuerst vergessen (Modulregel 3), dann mit der neuen Liste laden, solange der Reiter eine Unit zeigt.
    mFileName := mFrame.FileName;
    mFrame.Clear;
    if (mFileName <> '') and mFrame.Showing then
    begin
      mFrame.ShowFile(mFileName, Sections);
    end;
  end;
end;

procedure TAtlasIdeUnitProfile.Notification(AComponent: TComponent; AOperation: TOperation);
begin
  inherited Notification(AComponent, AOperation);
  if (AOperation = opRemove) and (FFrames <> nil) and (AComponent is TAtlasUnitProfileFrame) then
  begin
    FFrames.Remove(TAtlasUnitProfileFrame(AComponent));
  end;
end;

end.
