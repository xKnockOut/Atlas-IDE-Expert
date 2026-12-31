/// <summary>Vertrag zu Atlas.IDE.Designer.Forms.Internals.EventMap: Datentypen und die Schnittstelle der Logik, über
/// die das Hosting rechnet.</summary>
/// <remarks>
/// Vertrag zu Atlas.IDE.Designer.Forms.Internals.EventMap (#3093): Datentypen und die Schnittstelle der Logik, über die
/// das Hosting des Features rechnet. Die Logik selbst steht in Internals; die Shell reicht sie über die Zugänge
/// TAtlasLayoutLogic, TAtlasToolLogic, TAtlasModelLogic und TAtlasStateLogic (Atlas.IDE.Designer.Forms.Hosting.*Logic)
/// an das Hosting.</remarks>
unit Atlas.IDE.Designer.Forms.Contract.EventMap;

interface

uses
  Atlas.IDE.Designer.Forms.Contract.FormModel;

type
{$SCOPEDENUMS ON}
  TAtlasEventFinding = (None, Empty, Unassigned, Missing);
  TAtlasEventGroup = (Component, Event, Handler);
{$SCOPEDENUMS OFF}

  TAtlasEventHandler = record
    Name: string;
    /// <summary>Zeile des Methodenkopfs im Implementierungsteil (0-basiert); -1 ohne Rumpf.</summary>
    Line: Integer;
    /// <summary>Zeilen des Rumpfs samt Kopf; 0 ohne Rumpf.</summary>
    Lines: Integer;
    Empty: Boolean;
    /// <summary>Hat den Parameter Sender, sieht also wie ein Ereignis-Handler aus.</summary>
    IsEvent: Boolean;
  end;

  TAtlasEventRow = record
    /// <summary>'' bei einem Handler ohne Zuweisung.</summary>
    Component: string;
    ClassName: string;
    Event: string;
    Handler: string;
    Line: Integer;
    Lines: Integer;
    Finding: TAtlasEventFinding;
    /// <summary>Zuweisungen mit diesem Handler im Formular.</summary>
    UseCount: Integer;
  end;

  /// <summary>Logik von TAtlasEventMap für das Hosting.</summary>
  IAtlasEventMap = interface
    /// <summary>Veröffentlichte Methoden der Klasse AFormClass in AUnit mit ihrem Rumpf.</summary>
    ['{229A5503-FF8E-406A-AB2B-FB710981EEBC}']
    function Handlers(const AUnit, AFormClass: string): TArray<TAtlasEventHandler>;
    /// <summary>Eine Zeile je Zuweisung, danach je Ereignis-Handler ohne Zuweisung.</summary>
    function Rows(const AObjects: TArray<TAtlasFormObject>;
      const AHandlers: TArray<TAtlasEventHandler>): TArray<TAtlasEventRow>;
    /// <summary>AText in Komponente oder Handler; AEvent leer = alle Ereignisse.</summary>
    function Filter(const ARows: TArray<TAtlasEventRow>; const AText, AEvent: string;
      AOnlyFindings: Boolean): TArray<TAtlasEventRow>;
    /// <summary>Schlüssel der Zeile ARow für die Gruppierung AGroup (Ereignis, Handler oder Komponente).</summary>
    function GroupKey(const ARow: TAtlasEventRow; AGroup: TAtlasEventGroup): string;
    /// <summary>Nach dem Schlüssel von AGroup sortiert, sonst in der Reihenfolge von ARows.</summary>
    function Sorted(const ARows: TArray<TAtlasEventRow>; AGroup: TAtlasEventGroup): TArray<TAtlasEventRow>;
    /// <summary>Vorkommende Ereignisse, sortiert, ohne Doppelte.</summary>
    function Events(const ARows: TArray<TAtlasEventRow>): TArray<string>;
    /// <summary>Listenaufbau nach AGroup: Zeilennummern in ARows, -1 für eine Überschrift; AHeaders in der Reihenfolge
    /// ihres ersten Auftretens (k-te -1 = AHeaders[k]). Leerer Schlüssel unter ANoGroup, beim Handler die Zahl der
    /// Zuweisungen in Klammern.</summary>
    function Layout(const ARows: TArray<TAtlasEventRow>; AGroup: TAtlasEventGroup; const ANoGroup: string;
      out AHeaders: TArray<string>): TArray<Integer>;
    /// <summary>Zeilen von AHandler: Deklaration ADecl, Rumpf AFirst..ALast (samt einer Leerzeile, die sonst doppelt
    /// stünde); False ohne Deklaration oder Rumpf.</summary>
    function HandlerRange(const AUnit, AFormClass, AHandler: string; out ADecl, AFirst, ALast: Integer): Boolean;
  end;

implementation

end.
