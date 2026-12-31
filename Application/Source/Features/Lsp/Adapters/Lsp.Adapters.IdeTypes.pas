/// <summary>Nimmt die Meldung atlas/ideTypes des IDE-Plugins an und gibt sie an den Katalog der IDE-Typen.</summary>
/// <remarks>
/// Format der Meldung und Katalog: Lsp.Providers.IdeTypes. Den Katalog reicht die Shell herein.</remarks>
unit Lsp.Adapters.IdeTypes;

interface

uses
  System.JSON,
  Atlas.Common.JsonRpc.Contract,
  Lsp.Contract;

type
  TIdeTypesChangedEvent = reference to procedure(ACount: Integer);

  /// <summary>Nimmt atlas/ideTypes an und ersetzt den Stand des Katalogs.</summary>
  TLspIdeTypes = class(TNoRefCountObject, IJsonRpcFeature)
  public const
    cMethod = 'atlas/ideTypes';
  private
    FCatalog: ILspIdeTypeCatalog;
    FOnChanged: TIdeTypesChangedEvent;
    /// <summary>Ersetzt den Katalog durch die Meldung atlas/ideTypes und meldet die Zahl der Typen an
    /// OnChanged.</summary>
    procedure HandleNotification(const AParams: TJSONValue);
  public
    /// <summary>Meldungen gehen an ACatalog.</summary>
    constructor Create(const ACatalog: ILspIdeTypeCatalog);
    /// <summary>Registriert die Benachrichtigung atlas/ideTypes an ARegistrar.</summary>
    procedure Attach(const ARegistrar: IJsonRpcRegistrar);
    /// <summary>Katalog der IDE-Typen.</summary>
    property Catalog: ILspIdeTypeCatalog read FCatalog;
    /// <summary>Nach jeder Meldung mit der neuen Zahl der Typen (Thread des Dispatchers).</summary>
    property OnChanged: TIdeTypesChangedEvent read FOnChanged write FOnChanged;
  end;

implementation

{ TLspIdeTypes }

constructor TLspIdeTypes.Create(const ACatalog: ILspIdeTypeCatalog);
begin
  inherited Create;
  FCatalog := ACatalog;
end;

procedure TLspIdeTypes.HandleNotification(const AParams: TJSONValue);
var
  mCount: Integer;
begin
  mCount := FCatalog.Replace(AParams);
  if Assigned(FOnChanged) then
  begin
    FOnChanged(mCount);
  end;
end;

procedure TLspIdeTypes.Attach(const ARegistrar: IJsonRpcRegistrar);
begin
  ARegistrar.RegisterNotification(cMethod, HandleNotification);
end;

end.
