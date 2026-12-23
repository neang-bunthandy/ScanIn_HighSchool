<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\ClassModel;
use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;

class LecturerController extends Controller
{
    public function index(Request $request)
    {
        $lecturersQuery = User::where('role', 'lecturer')
            ->select('id', 'name', 'latin_name', 'email', 'classroom', 'phone', 'staff_id', 'status');

        $searchRaw = $request->input('search', $request->input('q'));
        if ($searchRaw !== null && trim((string) $searchRaw) !== '') {
            $searchClean = trim((string) ClassModel::toArabicDigits((string) $searchRaw));
            $likeTerm = '%' . $searchClean . '%';
            $lecturersQuery->where(function ($q) use ($likeTerm) {
                $q->where('name', 'like', $likeTerm)
                    ->orWhere('latin_name', 'like', $likeTerm)
                    ->orWhere('email', 'like', $likeTerm)
                    ->orWhere('staff_id', 'like', $likeTerm)
                    ->orWhere('phone', 'like', $likeTerm)
                    ->orWhere('classroom', 'like', $likeTerm);
            });
        }

        if ($request->filled('classroom')) {
            $lecturersQuery->where('classroom', strtoupper(trim((string) $request->classroom)));
        }

        if ($request->has('per_page') || $request->has('page') || $request->boolean('paginate')) {
            $perPage = (int) $request->input('per_page', 30);
            if ($perPage < 1) $perPage = 30;
            if ($perPage > 100) $perPage = 100;

            $paginator = $lecturersQuery->orderBy('id', 'desc')->paginate($perPage);
            return response()->json([
                'status' => true,
                'data' => $paginator->items(),
                'meta' => [
                    'current_page' => $paginator->currentPage(),
                    'last_page' => $paginator->lastPage(),
                    'per_page' => $paginator->perPage(),
                    'total' => $paginator->total(),
                    'from' => $paginator->firstItem() ?? 0,
                    'to' => $paginator->lastItem() ?? 0,
                ],
            ]);
        }

        return response()->json(['status' => true, 'data' => $lecturersQuery->orderBy('id', 'desc')->get()]);
    }

    public function store(Request $request)
    {
        if ($request->user() && !$request->user()->isAcademicAdmin()) {
            return response()->json([
                'status' => false,
                'message' => 'មានតែនាយកសាលា ឬនាយករងប៉ុណ្ណោះដែលអាចបង្កើតគណនីគ្រូបាន។',
            ], 403);
        }

        if ($request->has('staff_id') && $request->staff_id !== null) {
            $cleanStaff = trim((string) ClassModel::toArabicDigits((string) $request->staff_id));
            $request->merge(['staff_id' => $cleanStaff !== '' ? $cleanStaff : null]);
        }
        if ($request->has('phone') && $request->phone !== null) {
            $cleanPhone = trim((string) ClassModel::toArabicDigits((string) $request->phone));
            $request->merge(['phone' => $cleanPhone !== '' ? $cleanPhone : null]);
        }

        $request->validate([
            'name' => 'required|string|max:255',
            'latin_name' => 'nullable|string|max:255',
            'email' => 'required|email|unique:users,email',
            'password' => 'required|string|min:6',
            'staff_id' => 'nullable|string|max:50|unique:users,staff_id',
            'classroom' => 'nullable|string|max:50',
            'phone' => 'nullable|string|max:50',
        ]);

        $lecturer = User::create([
            'name' => trim($request->name),
            'latin_name' => $request->filled('latin_name') ? trim($request->latin_name) : null,
            'email' => strtolower(trim($request->email)),
            'password' => Hash::make($request->password),
            'role' => 'lecturer',
            'staff_id' => $request->staff_id,
            'classroom' => $request->classroom,
            'phone' => $request->phone,
            'status' => 'active',
        ]);

        return response()->json([
            'status' => true,
            'message' => 'បានបង្កើតគណនីគ្រូបង្រៀនដោយជោគជ័យ',
            'data' => $lecturer,
        ], 201);
    }

    public function update(Request $request, $id)
    {
        if ($request->user() && !$request->user()->isAcademicAdmin()) {
            return response()->json([
                'status' => false,
                'message' => 'មានតែនាយកសាលា ឬនាយករងប៉ុណ្ណោះដែលអាចកែប្រែគណនីគ្រូបាន។',
            ], 403);
        }

        $lecturer = User::where('role', 'lecturer')->find($id);
        if (!$lecturer) {
            return response()->json(['status' => false, 'message' => 'រកមិនឃើញគណនីគ្រូនេះទេ'], 404);
        }

        $request->validate([
            'name' => 'sometimes|required|string|max:255',
            'latin_name' => 'nullable|string|max:255',
            'email' => 'sometimes|required|email|unique:users,email,' . $id,
            'password' => 'nullable|string|min:6',
            'staff_id' => 'nullable|string|max:50|unique:users,staff_id,' . $id,
            'classroom' => 'nullable|string|max:50',
            'phone' => 'nullable|string|max:50',
        ]);

        if ($request->filled('name')) $lecturer->name = trim($request->name);
        if ($request->has('latin_name')) $lecturer->latin_name = $request->filled('latin_name') ? trim($request->latin_name) : null;
        if ($request->filled('email')) $lecturer->email = strtolower(trim($request->email));
        if ($request->filled('password')) $lecturer->password = Hash::make($request->password);
        if ($request->has('staff_id')) $lecturer->staff_id = $request->staff_id;
        if ($request->has('classroom')) $lecturer->classroom = $request->classroom;
        if ($request->has('phone')) $lecturer->phone = $request->phone;

        $lecturer->save();

        return response()->json([
            'status' => true,
            'message' => 'បានកែប្រែគណនីគ្រូបង្រៀនដោយជោគជ័យ',
            'data' => $lecturer,
        ]);
    }

    public function destroy(Request $request, $id)
    {
        if ($request->user() && !$request->user()->isAcademicAdmin()) {
            return response()->json([
                'status' => false,
                'message' => 'មានតែនាយកសាលា ឬនាយករងប៉ុណ្ណោះដែលអាចលុបគណនីគ្រូបាន។',
            ], 403);
        }

        $lecturer = User::where('role', 'lecturer')->find($id);
        if (!$lecturer) {
            return response()->json(['status' => false, 'message' => 'រកមិនឃើញគណនីគ្រូនេះទេ'], 404);
        }

        $lecturer->delete();
        return response()->json(['status' => true, 'message' => 'បានលុបគណនីគ្រូជោគជ័យ']);
    }
}
