/// <summary>IAtlasDesignSurface über den Formular-Designer der IDE.</summary>
/// <remarks>
/// IAtlasDesignSurface (Atlas.IDE.Designer.Forms.Contract) über den Formular-Designer
/// der IDE: IDesigner für Formular, Anlegen und Handler, der Formular-Editor
/// (IOTAFormEditor) für das Löschen samt Feld in der Klasse. Erzeugt nur die
/// Komposition des Moduls; die Werkzeuge holen die Surface über
/// TAtlasIdeDesignSurfaces (Atlas.IDE.Designer.Forms.Hosting.Surface). Nur im Hauptthread.</remarks>
unit Atlas.IDE.Designer.Adapters.Surface;

interface

uses
  System.Classes,
  System.TypInfo,
  ToolsAPI,
  DesignIntf,
  Atlas.IDE.Designer.Forms.Contract,
  Atlas.IDE.Designer.Forms.Contract.DuplicateRow;

type
  TAtlasIdeDesignSurface = class(TInterfacedObject, IAtlasDesignSurface)
  private
    FDesigner: IDesigner;
    FEditor: IOTAFormEditor;
    FDuplicateRow: IAtlasDuplicateRow;
    /// <summary>Formular-Editor zum Formular dieses Designers; nil, wenn er nicht im aktiven Fenster steht.</summary>
    function Editor: IOTAFormEditor;
  public
    /// <summary>AEditor darf nil sein: Dann sucht Delete den Editor im aktiven Fenster. ADuplicateRow
    /// hängt eine neue Komponente in das verlangte Elternelement (PlaceIn).</summary>
    constructor Create(const ADesigner: IDesigner; const AEditor: IOTAFormEditor;
      const ADuplicateRow: IAtlasDuplicateRow);
    /// <inheritdoc/>
    function Root: TComponent;
    /// <inheritdoc/>
    procedure Modified;
    /// <inheritdoc/>
    function DeleteComponent(const AKey: string): Boolean;
    /// <inheritdoc/>
    function CreateComponent(AClass: TComponentClass; AParent: TComponent): TComponent;
    /// <inheritdoc/>
    function MethodExists(const AName: string): Boolean;
    /// <inheritdoc/>
    function CreateMethod(const AName: string; ATypeData: PTypeData): TMethod;
    /// <inheritdoc/>
    function MethodName(const AMethod: TMethod): string;
  end;

implementation

uses
  Atlas.ToolsApi.Designer.View;

{ TAtlasIdeDesignSurface }

constructor TAtlasIdeDesignSurface.Create(const ADesigner: IDesigner; const AEditor: IOTAFormEditor;
  const ADuplicateRow: IAtlasDuplicateRow);
begin
  inherited Create;
  FDesigner := ADesigner;
  FEditor := AEditor;
  FDuplicateRow := ADuplicateRow;
end;

function TAtlasIdeDesignSurface.Editor: IOTAFormEditor;
begin
  Result := FEditor;
  if Result = nil then
  begin
    Result := TAtlasIdeDesignerView.CurrentFormEditor;
    if (Result <> nil) and (TAtlasIdeDesignerView.RootOf(Result) <> Root) then
    begin
      Result := nil;
    end;
  end;
end;

function TAtlasIdeDesignSurface.Root: TComponent;
begin
  Result := FDesigner.Root;
end;

procedure TAtlasIdeDesignSurface.Modified;
begin
  FDesigner.Modified;
end;

function TAtlasIdeDesignSurface.DeleteComponent(const AKey: string): Boolean;
var
  mEditor: IOTAFormEditor;
  mComponent: IOTAComponent;
begin
  mEditor := Editor;
  Result := False;
  if mEditor <> nil then
  begin
    mComponent := mEditor.FindComponent(AKey);
    Result := (mComponent <> nil) and mComponent.Delete;
  end;
end;

function TAtlasIdeDesignSurface.CreateComponent(AClass: TComponentClass; AParent: TComponent): TComponent;
begin
  Result := FDesigner.CreateComponent(AClass, AParent, 0, 0, 0, 0);
  // Der Designer legt Steuerelemente nicht immer im verlangten Elternelement an, sondern z. B. auf dem Formular; das
  // gilt für jedes Werkzeug (In Reihe duplizieren, Einpacken, Beschriftungen, Rückgängig).
  FDuplicateRow.PlaceIn(Result, AParent);
end;

function TAtlasIdeDesignSurface.MethodExists(const AName: string): Boolean;
begin
  Result := FDesigner.MethodExists(AName);
end;

function TAtlasIdeDesignSurface.CreateMethod(const AName: string; ATypeData: PTypeData): TMethod;
begin
  Result := FDesigner.CreateMethod(AName, ATypeData);
end;

function TAtlasIdeDesignSurface.MethodName(const AMethod: TMethod): string;
begin
  Result := FDesigner.GetMethodName(AMethod);
end;

end.
