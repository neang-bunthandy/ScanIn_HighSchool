<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\ClassModel;
use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;

class SubAdminController extends Controller
{
    public function index(Request $request)
    {
        if (!$request->user() || !$request->user()->isMasterAdmin()) {
            return response()->json([
                'status' => false,
                'message' => 'មានតែនាយកសាលាប៉ុណ្ណោះដែលអាចគ្រប់គ្រងគណនីនាយករង/លេខាធិការបាន។',
            ], 403);
        }

        $subAdmins = User::where('role', 'sub_admin')
            ->select('id', 'name', 'latin_name', 'email', 'classroom', 'phone', 'status', 'created_at')
            ->orderBy('id', 'desc')
            ->get();

        return response()->json(['status' => true, 'data' => $subAdmins]);
    }

    public function store(Request $request)
    {
        if (!$request->user() || !$request->user()->isMasterAdmin()) {
            return response()->json([
                'status' => false,
                'message' => 'មានតែនាយកសាលាប៉ុណ្ណោះដែលអាចបង្កើតគណនីនាយករង/លេខាធិការបាន។',
            ], 403);
        }

        $request->validate([
            'name' => 'required|string|max:255',
            'latin_name' => 'nullable|string|max:255',
            'email' => 'required|email|unique:users,email',
            'password' => 'required|string|min:6',
            'classroom' => 'nullable|string|max:50',
            'phone' => 'nullable|string|max:50',
        ]);

        $subAdmin = User::create([
            'name' => trim($request->name),
            'latin_name' => $request->filled('latin_name') ? trim($request->latin_name) : null,
            'email' => strtolower(trim($request->email)),
            'password' => Hash::make($request->password),
            'role' => 'sub_admin',
            'classroom' => $request->input('classroom', 'ការិយាល័យសាលា'),
            'phone' => $request->filled('phone') ? ClassModel::toArabicDigits(trim((string) $request->phone)) : null,
            'status' => 'active',
        ]);

        return response()->json([
            'status' => true,
            'message' => 'បានបង្កើតគណនីនាយករង/លេខាធិការដោយជោគជ័យ',
            'data' => $subAdmin,
        ], 201);
    }

    public function update(Request $request, $id)
    {
        if (!$request->user() || !$request->user()->isMasterAdmin()) {
            return response()->json([
                'status' => false,
                'message' => 'មានតែនាយកសាលាប៉ុណ្ណោះដែលអាចកែប្រែគណនីនេះបាន។',
            ], 403);
        }

        $subAdmin = User::where('role', 'sub_admin')->find($id);
        if (!$subAdmin) {
            return response()->json(['status' => false, 'message' => 'រកមិនឃើញគណនីនេះទេ'], 404);
        }

        $request->validate([
            'name' => 'sometimes|required|string|max:255',
            'latin_name' => 'nullable|string|max:255',
            'email' => 'sometimes|required|email|unique:users,email,' . $id,
            'password' => 'nullable|string|min:6',
            'classroom' => 'nullable|string|max:50',
            'phone' => 'nullable|string|max:50',
            'status' => 'nullable|in:active,inactive',
        ]);

        if ($request->filled('name')) {
            $subAdmin->name = trim($request->name);
        }
        if ($request->has('latin_name')) {
            $subAdmin->latin_name = $request->filled('latin_name') ? trim($request->latin_name) : null;
        }
        if ($request->filled('email')) {
            $subAdmin->email = strtolower(trim($request->email));
        }
        if ($request->filled('password')) {
            $subAdmin->password = Hash::make($request->password);
        }
        if ($request->has('classroom')) {
            $subAdmin->classroom = $request->classroom;
        }
        if ($request->has('phone')) {
            $subAdmin->phone = $request->phone;
        }
        if ($request->filled('status')) {
            $subAdmin->status = $request->status;
        }

        $subAdmin->save();

        return response()->json([
            'status' => true,
            'message' => 'បានកែប្រែគណនីដោយជោគជ័យ',
            'data' => $subAdmin,
        ]);
    }

    public function destroy(Request $request, $id)
    {
        if (!$request->user() || !$request->user()->isMasterAdmin()) {
            return response()->json([
                'status' => false,
                'message' => 'មានតែនាយកសាលាប៉ុណ្ណោះដែលអាចលុបគណនីនេះបាន។',
            ], 403);
        }

        $subAdmin = User::where('role', 'sub_admin')->find($id);
        if (!$subAdmin) {
            return response()->json(['status' => false, 'message' => 'រកមិនឃើញគណនីនេះទេ'], 404);
        }

        $subAdmin->delete();
        return response()->json(['status' => true, 'message' => 'បានលុបគណនីដោយជោគជ័យ']);
    }
}
