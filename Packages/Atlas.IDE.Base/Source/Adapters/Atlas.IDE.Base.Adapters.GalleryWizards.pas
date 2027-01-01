/// <summary>Galerie der IDE: meldet die Atlas-Assistenten unter der Kategorie „Atlas“ an und wieder ab.</summary>
/// <remarks>
/// Galerie der IDE für Atlas.IDE.Base.Core.Generate.Gallery (#1821): meldet je Eintrag einen
/// IOTARepositoryWizard80 unter der Kategorie „Atlas“ an (IOTAGalleryCategoryManager, unter „Delphi-Projekte“
/// bzw. „Delphi Projects“ der IDE) und wieder ab. Welche Assistenten gelten, entscheidet der Ablauf im Kern.
/// Nur im Hauptthread verwenden.</remarks>
unit Atlas.IDE.Base.Adapters.GalleryWizards;

interface

uses
  System.SysUtils,
  ToolsAPI,
  Atlas.IDE.Base.Foundation.Gallery;

type
  /// <summary>Galerie der laufenden IDE; merkt sich die Kategorie und die angemeldeten Assistenten.</summary>
  TAtlasIdeGalleryWizards = class(TInterfacedObject, IAtlasGalleryIde)
  private
    FCategory: IOTAGalleryCategory;
    /// <summary>Indizes von IOTAWizardServices.AddWizard.</summary>
    FWizards: TArray<Integer>;
    /// <summary>Kategorie „Atlas“ suchen oder anlegen, falls noch nicht geschehen.</summary>
    procedure CreateCategory;
  public
    /// <inheritdoc/>
    function Add(const AItems: TArray<TAtlasGalleryItem>; const ARun: TProc<string>): Integer;
    /// <inheritdoc/>
    procedure RemoveWizards;
    /// <inheritdoc/>
    procedure DeleteCategory;
  end;

implementation

uses
  Atlas.IDE.Base.Core.Generate.GalleryItems,
  Atlas.Plugin.Diagnostics.Contract,
  Atlas.Plugin.Diagnostics.Guard;

type
  /// <summary>Ein Assistent der Galerie; die IDE hält ihn bis RemoveWizard.</summary>
  TGalleryWizard = class(TNotifierObject, IOTAWizard, IOTARepositoryWizard, IOTARepositoryWizard60,
    IOTARepositoryWizard80, IOTAFormWizard)
  private
    FItem: TAtlasGalleryItem;
    FRun: TProc<string>;
    FCategory: IOTAGalleryCategory;
  public
    /// <summary>Assistent zu AItem in ACategory; ARun führt seinen Befehl aus.</summary>
    constructor Create(const AItem: TAtlasGalleryItem; const ACategory: IOTAGalleryCategory;
      const ARun: TProc<string>);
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

{ TGalleryWizard }

constructor TGalleryWizard.Create(const AItem: TAtlasGalleryItem; const ACategory: IOTAGalleryCategory;
  const ARun: TProc<string>);
begin
  inherited Create;
  FItem := AItem;
  FCategory := ACategory;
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
  Result := FCategory;
end;

function TGalleryWizard.GetPersonality: string;
begin
  Result := sDelphiPersonality;
end;

{ TAtlasIdeGalleryWizards }

procedure TAtlasIdeGalleryWizards.CreateCategory;
var
  mManager: IOTAGalleryCategoryManager;
begin
  if (FCategory <> nil) or not Supports(BorlandIDEServices, IOTAGalleryCategoryManager, mManager) then
  begin
    Exit;
  end;
  FCategory := mManager.FindCategory(TAtlasGallery.cCategoryId);
  if FCategory = nil then
  begin
    FCategory := mManager.AddCategory(mManager.FindCategory(sCategoryDelphiNew), TAtlasGallery.cCategoryId,
      TAtlasGallery.cCategoryName);
  end;
end;

function TAtlasIdeGalleryWizards.Add(const AItems: TArray<TAtlasGalleryItem>; const ARun: TProc<string>): Integer;
var
  mServices: IOTAWizardServices;
  mItem: TAtlasGalleryItem;
begin
  CreateCategory;
  if Supports(BorlandIDEServices, IOTAWizardServices, mServices) then
  begin
    for mItem in AItems do
    begin
      FWizards := FWizards + [mServices.AddWizard(TGalleryWizard.Create(mItem, FCategory, ARun))];
    end;
  end;
  Result := Length(FWizards);
end;

procedure TAtlasIdeGalleryWizards.RemoveWizards;
var
  mServices: IOTAWizardServices;
  mIndex: Integer;
begin
  if Supports(BorlandIDEServices, IOTAWizardServices, mServices) then
  begin
    for mIndex := High(FWizards) downto 0 do
    begin
      mServices.RemoveWizard(FWizards[mIndex]);
    end;
  end;
  FWizards := nil;
end;

procedure TAtlasIdeGalleryWizards.DeleteCategory;
var
  mManager: IOTAGalleryCategoryManager;
begin
  if (FCategory <> nil) and Supports(BorlandIDEServices, IOTAGalleryCategoryManager, mManager) then
  begin
    mManager.DeleteCategory(FCategory);
  end;
  FCategory := nil;
end;

end.
