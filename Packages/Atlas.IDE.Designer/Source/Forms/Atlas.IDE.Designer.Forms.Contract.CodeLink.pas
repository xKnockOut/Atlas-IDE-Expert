unit Atlas.IDE.Designer.Forms.Contract.CodeLink;

// Vertrag zu Atlas.IDE.Designer.Forms.CodeLink (#3093): Datentypen und die Schnittstelle der Logik, über die das
// Hosting des Features rechnet. Die Logik selbst steht in Root; die Shell reicht sie über die Zugänge
// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
// an das Hosting.

interface

uses
  Atlas.IDE.Designer.Forms.Contract.Components;

type
  /// <summary>Komponente im Designer; Event = Ereignis bei einem Handler („OnClick“), sonst ''.</summary>
  TAtlasDesignerTarget = record
    Component: string;
    Event: string;
    class function Create(const AComponent, AEvent: string): TAtlasDesignerTarget; static;
    /// <summary>„btnOk“ bzw. „btnOk.OnClick“.</summary>
    function Text: string;
  end;

  /// <summary>Logik von TAtlasDesignerLink für das Hosting.</summary>
  IAtlasDesignerLink = interface
    ['{380F8FB4-040F-4088-B57B-19E892553328}']
    function ChainAt(const ALine: string; ACharacter: Integer): TArray<string>;
    function MethodAt(const ALines: TArray<string>; ALine: Integer): string;
    function Targets(const AItems: TArray<TAtlasDesignerItem>; const AChain: TArray<string>;
      const AMethod: string): TArray<TAtlasDesignerTarget>;
  end;

implementation

uses
  System.SysUtils;


{ TAtlasDesignerTarget }

class function TAtlasDesignerTarget.Create(const AComponent, AEvent: string): TAtlasDesignerTarget;
begin
  Result.Component := AComponent;
  Result.Event := AEvent;
end;

function TAtlasDesignerTarget.Text: string;
begin
  Result := Component;
  if Event <> '' then
  begin
    Result := Result + '.' + Event;
  end;
end;

end.
