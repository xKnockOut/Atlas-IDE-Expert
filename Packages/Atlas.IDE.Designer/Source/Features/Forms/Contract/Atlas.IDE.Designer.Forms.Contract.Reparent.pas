/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.Reparent: Datentypen und die Schnittstelle der Logik, über
/// die das Hosting rechnet (#2565).</summary>
/// <remarks>Die Shell reicht die Logik über TAtlasLayoutLogic (Atlas.IDE.Designer.Forms.Hosting.LayoutLogic) an das
/// Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.Reparent;

interface

uses
  System.Types,
  Atlas.IDE.Designer.Forms.Contract.Anchors,
  Atlas.IDE.Designer.Forms.Contract.TabOrder;

type
{$SCOPEDENUMS ON}
  /// <summary>Align eines Steuerelements ohne VCL; Custom für alCustom.</summary>
  TAtlasReparentAlign = (None, Top, Bottom, Left, Right, Client, Custom);
  /// <summary>Befund beim Umhängen: Anker passen nicht zur neuen Lage, zweites alClient im Ziel.</summary>
  TAtlasReparentNoteKind = (AnchorRight, AnchorBottom, SecondClient);
{$SCOPEDENUMS OFF}

  /// <summary>Steuerelement, das umgehängt wird oder schon im Ziel liegt. Alle Lagen in
  /// einem gemeinsamen Koordinatensystem.</summary>
  TAtlasReparentItem = record
    Name: string;
    Bounds: TRect;
    Anchors: TAtlasAnchorSet;
    Align: TAtlasReparentAlign;
    /// <summary>-1 ohne TabOrder (kein TWinControl).</summary>
    TabOrder: Integer;
    /// <summary>Steuerelement AName mit Lage ABounds, Anchors, Align und TabOrder.</summary>
    class function Create(const AName: string; const ABounds: TRect; AAnchors: TAtlasAnchorSet;
      AAlign: TAtlasReparentAlign; ATabOrder: Integer): TAtlasReparentItem; static;
  end;

  TAtlasReparentNote = record
    Name: string;
    Kind: TAtlasReparentNoteKind;
  end;

  /// <summary>Ergebnis: neue Lage je umgehängtem Steuerelement (im Client des Ziels), TabOrder für alle mit
  /// TabOrder im Ziel (aufsteigend zu setzen) und Befunde. Blocked: nicht umhängen (zweites alClient).</summary>
  TAtlasReparentPlan = record
    Bounds: TArray<TRect>;
    TabOrders: TArray<TAtlasTabAssignment>;
    Notes: TArray<TAtlasReparentNote>;
    Blocked: Boolean;
  end;

  /// <summary>Logik von TAtlasReparent für das Hosting.</summary>
  IAtlasReparent = interface
    ['{6B0E2F55-3C1D-4E8A-9A57-1B7F0C3D9E21}']
    /// <summary>Darf AMoving nach ATargetChain[0] (ATargetChain: Ziel, dann seine Eltern)?</summary>
    function CanTarget(const AMoving, ATargetChain: TArray<string>; const ACurrentParent: string): Boolean;
    /// <summary>Plan für das Umhängen von AMoving in den Client ATargetClient neben AExisting; gesperrt bei zwei
    /// Steuerelementen mit Align Client.</summary>
    function Plan(const AMoving, AExisting: TArray<TAtlasReparentItem>; const ATargetClient: TRect;
      AMargin: Integer; ARightToLeft: Boolean): TAtlasReparentPlan;
  end;

implementation

{ TAtlasReparentItem }

class function TAtlasReparentItem.Create(const AName: string; const ABounds: TRect; AAnchors: TAtlasAnchorSet;
  AAlign: TAtlasReparentAlign; ATabOrder: Integer): TAtlasReparentItem;
begin
  Result.Name := AName;
  Result.Bounds := ABounds;
  Result.Anchors := AAnchors;
  Result.Align := AAlign;
  Result.TabOrder := ATabOrder;
end;

end.
