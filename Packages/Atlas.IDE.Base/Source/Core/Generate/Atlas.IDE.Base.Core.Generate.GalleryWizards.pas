/// <summary>Galerie der IDE: meldet die Atlas-Assistenten unter der Kategorie „Atlas“ an und wieder ab.</summary>
/// <remarks>
/// Galerie der IDE für Atlas.IDE.Base.Core.Generate.Gallery (#1821): meldet je Eintrag einen
/// IOTARepositoryWizard80 unter der Kategorie „Atlas“ an (IOTAGalleryCategoryManager, unter „Delphi-Projekte“
/// bzw. „Delphi Projects“ der IDE) und wieder ab. Welche Assistenten gelten, entscheidet der Ablauf im Kern.
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Base.Core.Generate.GalleryWizards;

interface

uses
  Atlas.IDE.Base.Core.Generate.Gallery;

type
  TAtlasIdeGalleryWizards = class
  public
    /// <summary>Zugang zur Galerie der laufenden IDE für TAtlasIdeGallery.Install.</summary>
    class function Ide: TAtlasGalleryIde; static;
  end;

implementation

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.IDE.Base.Core.Generate.GalleryItems;

type
  /// <summary>Ein Assistent der Galerie; die IDE hält ihn bis RemoveWizard.</summary>
  TGalleryWizard = class(TNotifierObject, IOTAWizard, IOTARepositoryWizard, IOTARepositoryWizard60,
    IOTARepositoryWizard80, IOTAFormWizard)
  private
    FItem: TAtlasGalleryItem;
    FRun: TProc<string>;
  public
    constructor Create(const AItem: TAtlasGalleryItem; const ARun: TProc<string>);
    { IOTAWizard }
    function GetIDString: string;
    function GetName: string;
    function GetState: TWizardState;
    procedure Execute;
    { IOTARepositoryWizard }
    function GetAuthor: string;
    function GetComment: string;
    function GetPage: string;
    function GetGlyph: THandle;
    { IOTARepositoryWizard60 }
    function GetDesigner: string;
    { IOTARepositoryWizard80 }
    function GetGalleryCategory: IOTAGalleryCategory;
    function GetPersonality: string;
  end;

var
  GCategory: IOTAGalleryCategory;
  /// <summary>Indizes von IOTAWizardServices.AddWizard.</summary>
  GWizards: TArray<Integer>;

procedure CreateCategory;
var
  mManager: IOTAGalleryCategoryManager;
begin
  if (GCategory <> nil) or not Supports(BorlandIDEServices, IOTAGalleryCategoryManager, mManager) then
  begin
    Exit;
  end;
  GCategory := mManager.FindCategory(TAtlasGallery.cCategoryId);
  if GCategory = nil then
  begin
    GCategory := mManager.AddCategory(mManager.FindCategory(sCategoryDelphiNew), TAtlasGallery.cCategoryId,
      TAtlasGallery.cCategoryName);
  end;
end;

function AddWizards(const AItems: TArray<TAtlasGalleryItem>; const ARun: TProc<string>): Integer;
var
  mServices: IOTAWizardServices;
  mItem: TAtlasGalleryItem;
begin
  CreateCategory;
  if Supports(BorlandIDEServices, IOTAWizardServices, mServices) then
  begin
    for mItem in AItems do
    begin
      GWizards := GWizards + [mServices.AddWizard(TGalleryWizard.Create(mItem, ARun))];
    end;
  end;
  Result := Length(GWizards);
end;

procedure RemoveWizards;
var
  mServices: IOTAWizardServices;
  mIndex: Integer;
begin
  if Supports(BorlandIDEServices, IOTAWizardServices, mServices) then
  begin
    for mIndex := High(GWizards) downto 0 do
    begin
      mServices.RemoveWizard(GWizards[mIndex]);
    end;
  end;
  GWizards := nil;
end;

procedure DeleteCategory;
var
  mManager: IOTAGalleryCategoryManager;
begin
  if (GCategory <> nil) and Supports(BorlandIDEServices, IOTAGalleryCategoryManager, mManager) then
  begin
    mManager.DeleteCategory(GCategory);
  end;
  GCategory := nil;
end;

{ TGalleryWizard }

constructor TGalleryWizard.Create(const AItem: TAtlasGalleryItem; const ARun: TProc<string>);
begin
  inherited Create;
  FItem := AItem;
  FRun := ARun;
end;

function TGalleryWizard.GetIDString: string;
begin
  Result := TAtlasGallery.WizardId(FItem.CommandId);
end;

function TGalleryWizard.GetName: string;
begin
  Result := FItem.Caption;
end;

function TGalleryWizard.GetState: TWizardState;
begin
  Result := [wsEnabled];
end;

procedure TGalleryWizard.Execute;
var
  mRun: TProc<string>;
  mCommandId: string;
begin
  mRun := FRun;
  if not Assigned(mRun) then
  begin
    Exit;
  end;
  mCommandId := FItem.CommandId;
  // Keine Exception an die IDE (#493).
  TAtlasGuard.Run(TAtlasFeature.Generate,
    procedure
    begin
      mRun(mCommandId);
    end);
end;

function TGalleryWizard.GetAuthor: string;
begin
  Result := TAtlasGallery.cCategoryName;
end;

function TGalleryWizard.GetComment: string;
begin
  Result := FItem.Comment;
end;

function TGalleryWizard.GetPage: string;
begin
  Result := TAtlasGallery.cCategoryName;
end;

function TGalleryWizard.GetGlyph: THandle;
begin
  // 0: Symbol der IDE für Assistenten.
  Result := 0;
end;

function TGalleryWizard.GetDesigner: string;
begin
  Result := dAny;
end;

function TGalleryWizard.GetGalleryCategory: IOTAGalleryCategory;
begin
  Result := GCategory;
end;

function TGalleryWizard.GetPersonality: string;
begin
  Result := sDelphiPersonality;
end;

{ TAtlasIdeGalleryWizards }

class function TAtlasIdeGalleryWizards.Ide: TAtlasGalleryIde;
begin
  Result := Default(TAtlasGalleryIde);
  Result.Add := AddWizards;
  Result.RemoveWizards := RemoveWizards;
  Result.DeleteCategory := DeleteCategory;
end;

end.
