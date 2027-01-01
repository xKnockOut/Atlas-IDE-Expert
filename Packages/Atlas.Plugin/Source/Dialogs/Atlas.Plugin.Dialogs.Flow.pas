/// <summary>Grundlage der Dienste hinter einem modalen Dialog: eine Instanz je Start, die auch nach dem Abmelden lebt,
/// bis der letzte Aufruf zurück ist.</summary>
/// <remarks>
/// Ein solcher Dienst fragt den Server, zeigt danach einen modalen Dialog und arbeitet nach dessen Schließen weiter.
/// In der Zwischenzeit kann das Modul abgemeldet werden; der Besitzer (Shell) ruft dann Close und lässt seine Referenz
/// los. Deshalb hält jeder, der später noch in den Dienst zurückkehrt, selbst eine Referenz:
/// - Serverantworten und Einträge in TAtlasMainThread fangen eine Variable vom Typ IAtlasDialogFlow ein und fragen sie
///   zuerst (IsCurrent, Take). Den Eintrag baut die Unit des Dienstes selbst, nicht diese: TAtlasMainThread ordnet ihn
///   nach seinem Code dem Package zu und verwirft ihn mit dessen Entladen.
/// - Eine Methode, die einen modalen Dialog zeigt, hält sich bis zu ihrem Ende über eine lokale Variable.
/// Nach Close ist der Dienst leer: keine Anfrage gilt mehr, Ready ist False, die Dienste der Shell sind vergessen
/// (Forget). Nur im Hauptthread.</remarks>
unit Atlas.Plugin.Dialogs.Flow;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Dialogs.Contract;

type
  /// <summary>Gemeinsamer Teil der Dienste: abmelden, ein Aufruf zur Zeit, Nummern der Anfragen.</summary>
  TAtlasDialogFlow = class(TInterfacedObject, IAtlasDialogFlow)
  private
    FClosed: Boolean;
    FBusy: Boolean;
    /// <summary>Nummer der letzten Anfrage; ältere Antworten fallen weg.</summary>
    FRequest: Integer;
  protected
    /// <summary>Vergisst die Dienste der Shell; läuft einmal, beim Abmelden.</summary>
    procedure Forget; virtual; abstract;
    /// <summary>Darf ein Aufruf beginnen: nicht abgemeldet und keiner läuft?</summary>
    function Ready: Boolean;
    /// <summary>Beginnt eine Anfrage und liefert ihre Nummer; ältere gelten nicht mehr.</summary>
    function NewRequest: Integer;
    /// <summary>Keine laufende Anfrage gilt mehr.</summary>
    procedure DropRequests;
    /// <summary>Läuft ein Aufruf, vom Holen bis zum Schließen des Dialogs?</summary>
    property Busy: Boolean read FBusy write FBusy;
  public
    /// <summary>Meldet ab, falls der Besitzer es nicht getan hat.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure Close;
    /// <inheritdoc/>
    function Closed: Boolean;
    /// <inheritdoc/>
    function IsCurrent(ARequest: Integer): Boolean;
    /// <inheritdoc/>
    function Take(ARequest: Integer): Boolean;
  end;

  /// <summary>Befehl und Abmelden für den Besitzer, der seinen Dienst erst beim Start bekommt.</summary>
  TAtlasDialogs = class
  public
    /// <summary>Führt den Befehl von AService aus; nichts ohne Dienst.</summary>
    class procedure Execute(const AService: IAtlasDialogCommand); static;
    /// <summary>Meldet AService ab; nichts ohne Dienst. Seine Referenz lässt der Besitzer danach selbst los.</summary>
    class procedure Close(const AService: IAtlasDialogFlow); static;
    /// <summary>Schreibt AText mit AMessage in die Meldungsansicht. Still bleibt es ohne Text und ohne AMessage: Ein
    /// abgemeldeter Dienst hat seine Dienste vergessen.</summary>
    class procedure Say(const AMessage: TProc<string>; const AText: string); static;
  end;

implementation

{ TAtlasDialogFlow }

destructor TAtlasDialogFlow.Destroy;
begin
  Close;
  inherited;
end;

procedure TAtlasDialogFlow.Close;
begin
  if FClosed then
  begin
    Exit;
  end;
  FClosed := True;
  DropRequests;
  Forget;
end;

function TAtlasDialogFlow.Closed: Boolean;
begin
  Result := FClosed;
end;

function TAtlasDialogFlow.Ready: Boolean;
begin
  Result := not FClosed and not FBusy;
end;

function TAtlasDialogFlow.NewRequest: Integer;
begin
  Inc(FRequest);
  Result := FRequest;
end;

procedure TAtlasDialogFlow.DropRequests;
begin
  Inc(FRequest);
end;

function TAtlasDialogFlow.IsCurrent(ARequest: Integer): Boolean;
begin
  Result := not FClosed and (ARequest = FRequest);
end;

function TAtlasDialogFlow.Take(ARequest: Integer): Boolean;
begin
  Result := IsCurrent(ARequest);
  if not Result then
  begin
    FBusy := False;
  end;
end;

{ TAtlasDialogs }

class procedure TAtlasDialogs.Execute(const AService: IAtlasDialogCommand);
begin
  if AService <> nil then
  begin
    AService.Execute;
  end;
end;

class procedure TAtlasDialogs.Close(const AService: IAtlasDialogFlow);
begin
  if AService <> nil then
  begin
    AService.Close;
  end;
end;

class procedure TAtlasDialogs.Say(const AMessage: TProc<string>; const AText: string);
begin
  if Assigned(AMessage) and (AText <> '') then
  begin
    AMessage(AText);
  end;
end;

end.
