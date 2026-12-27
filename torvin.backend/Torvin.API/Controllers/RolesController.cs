using Microsoft.AspNetCore.Mvc;
using Torvin.Model.Requests;
using Torvin.Model.Responses;
using Torvin.Model.SearchObjects;
using Torvin.Services.Services;

namespace Torvin.API.Controllers;

[Route("roles")]
public sealed class RolesController(IRoleService service)
    : BaseCRUDController<RoleResponse, RoleSearchObject, RoleRequest, RoleRequest>(service);
