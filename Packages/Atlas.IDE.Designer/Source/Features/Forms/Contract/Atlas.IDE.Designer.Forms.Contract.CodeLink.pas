/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.CodeLink: Datentypen und die Schnittstelle der Logik, über
/// die das Hosting rechnet.</summary>
/// <remarks>
/// Vertrag zu Atlas.IDE.Designer.Forms.Internals.CodeLink (#3093): Datentypen und die Schnittstelle der Logik, über die
/// das Hosting des Features rechnet. Die Logik selbst steht in Internals; die Shell reicht sie über die Zugänge
/// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
/// an das Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.CodeLink;

interface

uses
  Atlas.IDE.Designer.Forms.Contract.Components;

type
  /// <summary>Komponente im Designer; Event = Ereignis bei einem Handler („OnClick“), sonst ''.</summary>
  TAtlasDesignerTarget = record
    Component: string;
    Event: string;
    /// <summary>Ziel aus Komponente AComponent und Ereignis AEvent.</summary>
    class function Create(const AComponent, AEvent: string): TAtlasDesignerTarget; static;
    /// <summary>„btnOk“ bzw. „btnOk.OnClick“.</summary>
    function Text: string;
  end;

  /// <summary>Logik von TAtlasDesignerLink für das Hosting.</summary>
  IAtlasDesignerLink = interface
    /// <summary>Teile der Bezeichnerkette um ACharacter (0-basiert) bis einschließlich des Teils unter dem Cursor; leer
    /// ohne Bezeichner.</summary>
    ['{380F8FB4-040F-4088-B57B-19E892553328}']
    function ChainAt(const ALine: string; ACharacter: Integer): TArray<string>;
    /// <summary>Methode (ohne Klasse), in deren Kopf oder Rumpf die Zeile ALine (0-basiert) liegt; '' sonst.</summary>
    function MethodAt(const ALines: TArray<string>; ALine: Integer): string;
    /// <summary>Ziele im Formular zu AChain und AMethod; AItems sind die Komponenten samt Formular.</summary>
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
