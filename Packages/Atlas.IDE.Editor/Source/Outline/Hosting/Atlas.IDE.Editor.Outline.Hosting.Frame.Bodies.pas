/// <summary>Stelle der Schreibmarke und Anlegen fehlender Rümpfe im Seitenfenster „Gliederung“.</summary>
/// <remarks>
/// Stelle der Schreibmarke und Anlegen fehlender Rümpfe in der Gliederung
/// (#2577, #3096).</remarks>
unit Atlas.IDE.Editor.Outline.Hosting.Frame.Bodies;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.IDE.Editor.Outline.Hosting.BodyPlan,
  Atlas.IDE.Editor.Outline.Hosting.Frame.Plans;

type
  /// <summary>Stelle der Schreibmarke und Anlegen fehlender Rümpfe (#2577).</summary>
  TAtlasOutlineFrameBodies = class(TAtlasOutlineFramePlans)
  private
    /// <summary>Knoten am Cursor (CursorAt); -1 ohne.</summary>
    FCursorNode: Integer;
    /// <summary>Fehlende Rümpfe dürfen angelegt werden (OnCreateBodies ist verdrahtet).</summary>
    FCanCreateBodies: Boolean;
    /// <summary>Knopf „Alle fehlenden anlegen (n)“ für den Typ am Cursor zeigen oder verbergen.</summary>
    procedure UpdateBodiesButton;
    /// <summary>Rümpfe anlegen möglich? Schaltet den Knopf mit.</summary>
    procedure SetCanCreateBodies(AValue: Boolean);
  protected
    procedure NodesChanged; override;
    /// <summary>Menüeinträge „Rumpf anlegen“ und „Alle fehlenden Rümpfe anlegen (n)“ für ANode.</summary>
    procedure UpdateBodyItems(ANode: Integer);
  public
    constructor Create(AOwner: TComponent); override;
    /// <summary>Stelle der Schreibmarke (0-basiert) für den Knopf „Alle fehlenden anlegen“, ohne Auswahl.
    /// </summary>
    procedure CursorAt(ALine, ACharacter: Integer);
    /// <summary>Anfrage für alle fehlenden Rümpfe des Typs am Cursor; leer ohne.</summary>
    function CursorBodies: TAtlasOutlineBodyRequest;
    /// <summary>Einträge und Knopf zum Anlegen fehlender Rümpfe zeigen.</summary>
    property CanCreateBodies: Boolean read FCanCreateBodies write SetCanCreateBodies;
  end;

implementation

uses
  Atlas.IDE.Editor.Outline.Hosting.Texts,
  Atlas.Plugin.Outline.Model;

constructor TAtlasOutlineFrameBodies.Create(AOwner: TComponent);
begin
  inherited Create(AOwner);
  FCursorNode := -1;
end;

procedure TAtlasOutlineFrameBodies.NodesChanged;
begin
  inherited NodesChanged;
  FCursorNode := -1;
  UpdateBodiesButton;
end;

procedure TAtlasOutlineFrameBodies.SetCanCreateBodies(AValue: Boolean);
begin
  FCanCreateBodies := AValue;
  UpdateBodiesButton;
end;

function TAtlasOutlineFrameBodies.CursorBodies: TAtlasOutlineBodyRequest;
begin
  Result := TAtlasOutlineBodyPlan.ForType(FNodes, FCursorNode);
end;

procedure TAtlasOutlineFrameBodies.UpdateBodiesButton;
var
  mRequest: TAtlasOutlineBodyRequest;
begin
  mRequest := CursorBodies;
  FBodiesButton.Visible := FCanCreateBodies and not mRequest.IsEmpty;
  if FBodiesButton.Visible then
  begin
    FBodiesButton.Caption := TAtlasOutlineWindowStrings.Fmt(TAtlasOutlineWindowTextId.OutlineCreateAllMissing,
      [Length(mRequest.Nodes)]);
  end;
end;

procedure TAtlasOutlineFrameBodies.CursorAt(ALine, ACharacter: Integer);
begin
  FCursorNode := TAtlasOutline.NodeAt(FNodes, ALine, ACharacter);
  UpdateBodiesButton;
end;

procedure TAtlasOutlineFrameBodies.UpdateBodyItems(ANode: Integer);
var
  mAll: TAtlasOutlineBodyRequest;
begin
  FBodyItem.Visible := FCanCreateBodies and not TAtlasOutlineBodyPlan.ForMember(FNodes, ANode).IsEmpty;
  mAll := TAtlasOutlineBodyPlan.ForType(FNodes, ANode);
  // Fehlt nur dieser eine Rumpf, genügt „Rumpf anlegen“.
  FAllBodiesItem.Visible := FCanCreateBodies and not mAll.IsEmpty and not (FBodyItem.Visible and
    (Length(mAll.Nodes) = 1));
  FAllBodiesItem.Caption := TAtlasOutlineWindowStrings.Fmt(TAtlasOutlineWindowTextId.OutlineCreateAllBodies,
    [Length(mAll.Nodes)]);
end;

end.
